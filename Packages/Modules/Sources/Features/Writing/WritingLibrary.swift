import Foundation
import Observation

/// The writings on the device as the screens show them: read from `store` once, then changed by
/// writings started, edits, and what a sync takes in. A writing started is neither saved nor
/// synced, nor in the list, until its first edit, and is dropped if it is left with none. An edit is saved off the main actor once edits have rested
/// for `rest`, or at `saveNow()`; what a sync takes in is saved as it comes. Both are changed on
/// the main actor, so a sync never saves over an edit it hasn't seen.
@Observable final class WritingLibrary {
  @ObservationIgnored let store: any WritingStore
  /// Nil until the store has been read.
  private(set) var writings: Result<[Writing], any Error>?
  /// The list's rows, one per writing, each as its writing was last saved. Nil until the store has
  /// been read, and failed as `writings` did.
  private(set) var rows: Result<[WritingRow], any Error>?
  /// The last save that failed, until `dismissUnsaved()`. Its edits stay in `writings` and go in
  /// the next save.
  private(set) var unsaved: (any Error)?
  /// The writings edited since they were last saved.
  @ObservationIgnored private var edited: Set<Writing.ID> = []
  /// The writings started and not yet edited.
  @ObservationIgnored private var untouched: Set<Writing.ID> = []
  @ObservationIgnored private var due: Task<Void, Never>?
  /// The save running, which the next one waits for, so saves land in the order they were made.
  @ObservationIgnored private var saving: Task<Void, Never>?
  @ObservationIgnored private let rest: Duration

  /// How long edits rest before they are saved.
  static let rest = Duration.seconds(1)

  init(store: any WritingStore, rest: Duration = WritingLibrary.rest) {
    self.store = store
    self.rest = rest
  }

  /// Reads the store, with `samples` saved first when it holds none.
  func load(seedingWhenEmpty samples: [Writing]) {
    writings = Result { try store.all(seedingWhenEmpty: samples) }
    rows = writings?.map { $0.map(WritingRow.init) }
  }

  /// Starts a writing with no title or body at `now`, and answers its ID; nil while the store hasn't
  /// been read, or couldn't be.
  func start(at now: Date) -> Writing.ID? {
    guard case .success(var all) = writings else { return nil }
    let writing = Writing(title: "", body: "", updated: now)
    all.append(writing)
    writings = .success(all)
    untouched.insert(writing.id)
    return writing.id
  }

  /// Whether the writing with `id` was started and never edited.
  func isUntouched(_ id: Writing.ID) -> Bool {
    untouched.contains(id)
  }

  /// Keeps the writing with `id` as if edited, to be saved, listed, and synced.
  func keep(_ id: Writing.ID) {
    guard untouched.remove(id) != nil else { return }
    edited.insert(id)
  }

  /// Drops the writing with `id` if it was started and never edited.
  func dropIfUntouched(_ id: Writing.ID) {
    guard untouched.remove(id) != nil, case .success(var all) = writings else { return }
    all.removeAll { $0.id == id }
    writings = .success(all)
  }

  /// Makes `change` to the writing with `id`, to be saved once edits rest; answers false when the
  /// change left it as it was.
  @discardableResult
  func edit(_ id: Writing.ID, at now: Date, _ change: (inout Writing) -> Void) -> Bool {
    guard case .success(var all) = writings, all.edit(id, at: now, change) != nil else {
      return false
    }
    writings = .success(all)
    untouched.remove(id)
    edited.insert(id)
    due?.cancel()
    due = Task { [rest] in
      do {
        try await Task.sleep(for: rest)
      } catch {
        return
      }
      await saveNow()
    }
    return true
  }

  /// Saves every edit not yet saved, off the main actor, and returns once it is saved or has
  /// failed.
  func saveNow() async {
    due?.cancel()
    due = nil
    let before = saving
    let ids = edited
    edited = []
    let store = store
    let save = Task {
      await before?.value
      // Read now, not when the save was asked for: what a sync took in meanwhile is saved.
      guard case .success(let all) = writings else { return }
      let toSave = all.filter { ids.contains($0.id) }
      guard !toSave.isEmpty else { return }
      switch await Self.save(toSave, to: store) {
      case .success(let rows):
        replace(rows)
      case .failure(let error):
        edited.formUnion(ids)
        unsaved = error
      }
    }
    saving = save
    await save.value
    if saving == save { saving = nil }
  }

  /// Returns once no save is running, those asked for while waiting included.
  private func savesSettled() async {
    while let running = saving {
      await running.value
      if saving == running { saving = nil }
    }
  }

  /// Saves `writings` to `store` off the main actor and answers their rows.
  @concurrent
  private nonisolated static func save(_ writings: [Writing], to store: any WritingStore) async
    -> Result<[WritingRow], any Error>
  {
    Result {
      try writings.map { writing in
        try store.save(writing)
        return WritingRow(writing)
      }
    }
  }

  func dismissUnsaved() {
    unsaved = nil
  }

  /// Every writing read from the store or edited since, for a sync. Throws while the store hasn't
  /// been read, or couldn't be.
  func forSync() throws -> [Writing] {
    try read().filter { !untouched.contains($0.id) }
  }

  private func read() throws -> [Writing] {
    switch writings {
    case .success(let all): return all
    case .failure(let error): throw error
    case nil: throw NotReadYet()
    }
  }

  /// Saves `writing` from a sync in place of the one with its ID, once the saves running land, after `copy`, the device's edit
  /// kept as a new writing, when there is one. Saves neither when the one with its ID changed
  /// since the sync read it: `seen` is its updated time then, nil when there was none.
  func takeIn(_ writing: Writing, keeping copy: Writing? = nil, seen: Date?) async throws {
    // After every save running, so none lands over what is taken in. Nothing waits between the
    // check below and the writes.
    await savesSettled()
    var all = try read()
    guard all.first(where: { $0.id == writing.id })?.updated == seen else {
      throw EditedDuringSync(id: writing.id)
    }
    defer { writings = .success(all) }
    for saved in [copy, writing].compactMap(\.self) {
      try store.save(saved)
      if let index = all.firstIndex(where: { $0.id == saved.id }) {
        all[index] = saved
      } else {
        all.append(saved)
      }
      replace([WritingRow(saved)])
    }
  }

  /// Puts `new` in place of the rows with their IDs, adding those that have none.
  private func replace(_ new: [WritingRow]) {
    guard case .success(var all) = rows else { return }
    for row in new {
      if let index = all.firstIndex(where: { $0.id == row.id }) {
        all[index] = row
      } else {
        all.append(row)
      }
    }
    rows = .success(all)
  }

  struct NotReadYet: LocalizedError {
    var errorDescription: String? {
      "文書をまだ読み込んでいません。"
    }
  }
}
