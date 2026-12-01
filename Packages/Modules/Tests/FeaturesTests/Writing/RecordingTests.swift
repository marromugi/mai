import SwiftUI
import Testing

@testable import Features

@MainActor
struct RecordingTests {
  private let store = RecordingStore(
    directory: .temporaryDirectory.appending(path: UUID().uuidString))

  /// What is recorded is kept with its length and levels once finished, and its temporary file goes.
  @Test func aFinishedRecordingIsKept() async throws {
    let sound = StandInRecording()
    sound.duration = 3
    var kept: [UUID] = []
    let session = RecordingSession(microphone: .standIn(sound), store: store) { kept.append($0) }
    let run = Task { await session.run() }
    try await settle { !session.levels.isEmpty }
    await session.finish()
    await run.value
    let id = try #require(kept.first)
    #expect(kept == [session.id])
    let info = try #require(await store.info(id))
    #expect(info.duration == 3)
    #expect(info.levels.allSatisfy { $0 == 0.5 })
    #expect(!info.levels.isEmpty)
    #expect(try Data(contentsOf: store.sound(of: id)) == Data("sound".utf8))
    #expect(sound.stops == 1)
    let file = try #require(sound.file)
    #expect(!FileManager.default.fileExists(atPath: file.path))
  }

  /// A recording that ends on its own, as when a call comes in, is kept as far as it went.
  @Test func anInterruptedRecordingIsKept() async throws {
    let sound = StandInRecording()
    sound.duration = 2
    var kept: [UUID] = []
    let session = RecordingSession(microphone: .standIn(sound), store: store) { kept.append($0) }
    let run = Task { await session.run() }
    try await settle { session.duration == 2 }
    sound.duration = 0
    sound.ended()
    try await settle { !kept.isEmpty }
    await run.value
    let id = try #require(kept.first)
    #expect(await store.info(id)?.duration == 2)
  }

  /// A recording thrown away leaves nothing, in the store or beside it.
  @Test func aDiscardedRecordingLeavesNothing() async throws {
    let sound = StandInRecording()
    let session = RecordingSession(microphone: .standIn(sound), store: store) { _ in
      Issue.record("A discarded recording was kept.")
    }
    let run = Task { await session.run() }
    try await settle { !session.levels.isEmpty }
    session.discard()
    await run.value
    #expect(sound.stops == 1)
    let file = try #require(sound.file)
    #expect(!FileManager.default.fileExists(atPath: file.path))
    #expect(!FileManager.default.fileExists(atPath: store.directory.path))
  }

  /// Without the person's permission nothing is recorded.
  @Test func withoutPermissionNothingIsRecorded() async {
    let sound = StandInRecording()
    let session = RecordingSession(microphone: .standIn(sound, allowed: false), store: store) { _ in
    }
    await session.run()
    guard case .denied = session.phase else {
      Issue.record("\(session.phase)")
      return
    }
    #expect(sound.file == nil)
  }

  /// A recording the store can't keep waits, whole, and is kept when it can.
  @Test func anUnkeptRecordingCanBeKeptAgain() async throws {
    let sound = StandInRecording()
    var kept: [UUID] = []
    try Data().write(to: store.directory)
    let session = RecordingSession(microphone: .standIn(sound), store: store) { kept.append($0) }
    let run = Task { await session.run() }
    try await settle { !session.levels.isEmpty }
    await session.finish()
    await run.value
    guard case .unkept = session.phase else {
      Issue.record("\(session.phase)")
      return
    }
    try FileManager.default.removeItem(at: store.directory)
    await session.finish()
    #expect(kept.count == 1)
  }

  /// Copying that fails part of the way leaves nothing in the way of the next try.
  @Test func aRecordingHalfKeptCanBeKeptAgain() async throws {
    let file = URL.temporaryDirectory.appending(path: UUID().uuidString)
    let id = UUID()
    let info = RecordingInfo(duration: 1, measured: [])
    await #expect(throws: UnkeptRecording.self) { try await store.keep(file, as: id, info: info) }
    #expect(try FileManager.default.contentsOfDirectory(atPath: store.directory.path).isEmpty)
    try Data("sound".utf8).write(to: file)
    try await store.keep(file, as: id, info: info)
    #expect(await store.info(id) == info)
  }

  /// The longest measured holds, and what was recorded since is in it.
  @Test func theDurationIsTheLongest() async throws {
    let sound = StandInRecording()
    sound.duration = 2
    let session = RecordingSession(microphone: .standIn(sound), store: store) { _ in }
    let run = Task { await session.run() }
    try await settle { session.duration == 2 }
    sound.duration = 0
    let measured = session.levels.count
    try await settle { session.levels.count > measured + 1 }
    #expect(session.duration == 2)
    sound.duration = 5
    sound.level = .nan
    await session.finish()
    await run.value
    let info = try #require(await store.info(session.id))
    #expect(info.duration == 5)
  }

  /// A level that is no number is silence, and the recording is kept.
  @Test func aLevelThatIsNoNumberIsSilence() async throws {
    let sound = StandInRecording()
    sound.level = .nan
    let session = RecordingSession(microphone: .standIn(sound), store: store) { _ in }
    let run = Task { await session.run() }
    try await settle { !session.levels.isEmpty }
    await session.finish()
    await run.value
    #expect(await store.info(session.id)?.levels.allSatisfy { $0 == 0 } == true)
  }

  /// Closed while the person is asked, it stays closed whatever they answer; and it starts once.
  @Test(arguments: [true, false])
  func closedWhileAskedStaysClosed(_ allowed: Bool) async throws {
    let sound = StandInRecording()
    let (answer, answering) = AsyncStream<Void>.makeStream()
    let standIn = Microphone.standIn(sound)
    let session = RecordingSession(
      microphone: Microphone(
        allowed: {
          for await _ in answer { break }
          return allowed
        }, record: standIn.record), store: store
    ) { _ in Issue.record("Kept.") }
    await session.finish()
    guard case .asking = session.phase else {
      Issue.record("\(session.phase)")
      return
    }
    let run = Task { await session.run() }
    await Task.yield()
    session.discard()
    answering.finish()
    await run.value
    await session.run()
    guard case .closed = session.phase else {
      Issue.record("\(session.phase)")
      return
    }
    #expect(sound.file == nil)
  }

  /// Thrown away while it is being kept, it isn't in the store and isn't put in.
  @Test func discardedWhileKeptIsGone() async throws {
    let sound = StandInRecording()
    let session = RecordingSession(microphone: .standIn(sound), store: store) { _ in
      Issue.record("A discarded recording was kept.")
    }
    let run = Task { await session.run() }
    try await settle { !session.levels.isEmpty }
    let keeping = Task { await session.finish() }
    while case .recording = session.phase { await Task.yield() }
    session.discard()
    await keeping.value
    await run.value
    guard case .closed = session.phase else {
      Issue.record("\(session.phase)")
      return
    }
    #expect(await store.info(session.id) == nil)
    #expect(try FileManager.default.contentsOfDirectory(atPath: store.directory.path).isEmpty)
  }

  /// Thrown away while keeping it fails, it is gone too.
  @Test func discardedWhileKeepingFailsIsGone() async throws {
    let sound = StandInRecording()
    try Data().write(to: store.directory)
    let session = RecordingSession(microphone: .standIn(sound), store: store) { _ in
      Issue.record("A discarded recording was kept.")
    }
    let run = Task { await session.run() }
    try await settle { !session.levels.isEmpty }
    let keeping = Task { await session.finish() }
    while case .recording = session.phase { await Task.yield() }
    session.discard()
    await keeping.value
    await run.value
    guard case .closed = session.phase else {
      Issue.record("\(session.phase)")
      return
    }
    let file = try #require(sound.file)
    #expect(!FileManager.default.fileExists(atPath: file.path))
  }

  /// Cancelled while the person is asked, it doesn't start.
  @Test func cancelledWhileAskedDoesNotStart() async {
    let sound = StandInRecording()
    let standIn = Microphone.standIn(sound)
    let session = RecordingSession(
      microphone: Microphone(
        allowed: {
          while !Task.isCancelled { await Task.yield() }
          return true
        }, record: standIn.record), store: store
    ) { _ in }
    let run = Task { await session.run() }
    await Task.yield()
    run.cancel()
    await run.value
    #expect(sound.file == nil)
  }

  /// Levels are kept in the order they were heard.
  @Test func levelsAreKeptInOrder() async throws {
    let sound = StandInRecording()
    sound.level = 0.25
    let session = RecordingSession(microphone: .standIn(sound), store: store) { _ in }
    let run = Task { await session.run() }
    try await settle { !session.levels.isEmpty }
    sound.level = 0.75
    try await settle { session.levels.contains(0.75) }
    session.discard()
    await run.value
    #expect(session.levels.first == 0.25)
    #expect(session.levels.last == 0.75)
  }

  /// The end of one that played before doesn't end the one that plays.
  @Test func anEndIsItsOwn() throws {
    let file = URL.temporaryDirectory.appending(path: "\(UUID().uuidString).wav")
    try Self.silence.write(to: file)
    let playback = RecordingPlayback()
    let (one, two) = (UUID(), UUID())
    playback.toggle(one, in: file)
    let before = playback.turn
    playback.toggle(two, in: file)
    playback.ended(before)
    #expect(playback.current == two)
    playback.ended(playback.turn)
    #expect(playback.current == nil)
  }

  /// What plays stops once it isn't in the writing.
  @Test func playbackStopsOnceItsRecordingIsGone() throws {
    let file = URL.temporaryDirectory.appending(path: "\(UUID().uuidString).wav")
    try Self.silence.write(to: file)
    let playback = RecordingPlayback()
    let id = UUID()
    playback.toggle(id, in: file)
    #expect(playback.isPlaying)
    playback.stop(unlessIn: [BodyRecording(id: id, location: 0)])
    #expect(playback.isPlaying)
    playback.stop(unlessIn: [BodyRecording(id: UUID(), location: 0)])
    #expect(!playback.isPlaying && playback.current == nil)
  }

  /// Ten seconds of silence, as a WAV file.
  private static let silence: Data = {
    func bytes(_ number: UInt32) -> Data { withUnsafeBytes(of: number.littleEndian) { Data($0) } }
    let count: UInt32 = 8_000 * 10
    var wav = Data("RIFF".utf8) + bytes(36 + count) + Data("WAVEfmt ".utf8) + bytes(16)
    wav += bytes(0x0001_0001) + bytes(8_000) + bytes(8_000) + bytes(0x0008_0001)
    return wav + Data("data".utf8) + bytes(count) + Data(repeating: 128, count: Int(count))
  }()

  /// A recording the device doesn't have has no info.
  @Test func aMissingRecordingHasNoInfo() async {
    #expect(await store.info(UUID()) == nil)
  }

  @Test func levelsAreTheAverageOfEachStretch() {
    #expect([Float]([0.25, 0.75, 0, 0.5]).averaged(in: 2) == [0.5, 0.25])
    #expect([Float]([0.25, 0.75]).averaged(in: 4) == [0.25, 0.25, 0.75, 0.75])
    #expect([Float]().averaged(in: 2) == [0, 0])
    #expect(
      RecordingInfo(duration: 1, measured: Array(repeating: 1, count: 900)).levels.count == 64)
    #expect(RecordingInfo(duration: 1, measured: [1]).levels == [1])
  }

  @Test(arguments: [(0, "00:00"), (59.9, "00:59"), (131, "02:11"), (3731, "1:02:11")])
  func lengthsAreShownAsAClock(_ seconds: TimeInterval, _ clock: String) {
    #expect(seconds.clock == clock)
  }

  /// Waits until `done` holds. The limit is long, as a whole run holds the main actor for most of a
  /// minute.
  private func settle(until done: () -> Bool) async throws {
    let deadline = Date(timeIntervalSinceNow: 300)
    while !done(), Date() < deadline {
      try await Task.sleep(for: .milliseconds(20))
    }
    #expect(done())
  }
}

struct BodyRecordingTests {
  private let mark = BodyRecording.character

  /// Only recordings where the body has their character are kept, in order, one to a place.
  @Test func recordingsAreFittedToTheBody() {
    let (a, b) = (UUID(), UUID())
    let saved = [
      BodyRecording(id: b, location: 3), BodyRecording(id: a, location: 1),
      BodyRecording(id: b, location: 1), BodyRecording(id: a, location: 0),
      BodyRecording(id: a, location: -1), BodyRecording(id: a, location: 4),
    ]
    #expect(
      saved.fitted(to: "朝\(mark)\n\(mark)") == [
        BodyRecording(id: a, location: 1), BodyRecording(id: b, location: 3),
      ])
  }

  /// Writings that differ in their recordings alone are not the same.
  @Test func recordingsTellWritingsApart() {
    let writing = Writing(
      title: "朝", body: mark, recordings: [BodyRecording(id: UUID(), location: 0)])
    var other = writing
    other.recordings = []
    #expect(writing != other)
    func text(_ writing: Writing) -> WritingText {
      WritingText(
        title: writing.title, body: writing.body, links: [], recordings: writing.recordings)
    }
    #expect(text(writing) != text(other))
  }

  /// A writing with no recordings seals to the bytes it did before there were any.
  @Test func aWritingWithNoRecordingsSealsAsBefore() throws {
    let before = Data(#"{"body":"a","links":[],"photos":[],"title":"t"}"#.utf8)
    let contents = try JSONDecoder().decode(Writing.Contents.self, from: before)
    #expect(try contents.encoded() == before)
  }

  /// A saved writing keeps its recordings, and one saved before them reads as having none.
  @Test func aWritingKeepsItsRecordings() throws {
    let writing = Writing(
      title: "朝", body: "a\n\(mark)\n", recordings: [BodyRecording(id: UUID(), location: 2)])
    let data = try JSONEncoder().encode(writing)
    #expect(try JSONDecoder().decode(Writing.self, from: data) == writing)
    var old = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
    for unreadable in [nil, "x", [["id": "x"]]] as [Any?] {
      old["recordings"] = unreadable
      let read = try JSONDecoder().decode(
        Writing.self, from: JSONSerialization.data(withJSONObject: old))
      #expect(read.recordings.isEmpty)
      #expect(read.body == writing.body)
    }
    let contents = try JSONDecoder().decode(
      Writing.Contents.self, from: Writing.Contents(writing).encoded())
    #expect(contents.recordings == writing.recordings)
  }

  /// A change to the recordings alone is an edit, and they aren't counted as characters.
  @Test func recordingsAreTheWritings() {
    let writing = Writing(
      title: "", body: "a\(mark)", recordings: [BodyRecording(id: UUID(), location: 1)])
    var all = [writing]
    #expect(all.edit(writing.id, at: .now) { $0.recordings = [] } != nil)
    #expect(WritingRow(writing).characterCount == 1)
  }
}

struct VoiceLetterTests {
  private func line(_ width: CGFloat = 330, _ height: CGFloat = 37.5) -> VoiceLetter.Line {
    VoiceLetter.Line(
      rect: CGRect(x: 0, y: 0, width: width, height: height), loops: 20, start: 40)
  }

  /// However loud the voice and whatever the recording, the line stays within its rect.
  @Test func aLineStaysWithinItsRect() {
    for line in [line(), line(220, 28)] {
      for seed in UInt32(0)..<200 {
        for stroke in VoiceLetter(seed: seed).strokes(line, to: 60, level: { _ in 1 }) {
          let bounds = stroke.path.boundingRect.insetBy(
            dx: -stroke.width / 2, dy: -stroke.width / 2)
          #expect(line.rect.contains(bounds))
        }
      }
    }
  }

  /// A recording's letter is always the same, and another's is another.
  @Test func aRecordingsLetterIsItsOwn() throws {
    let id = try #require(UUID(uuidString: "11111111-1111-4111-8111-111111111111"))
    let other = try #require(UUID(uuidString: "11111111-1111-4111-8111-111111111112"))
    func strokes(_ id: UUID) -> [VoiceLetter.Stroke] {
      VoiceLetter(id: id).strokes(line(), to: 60) { _ in 0.8 }
    }
    #expect(VoiceLetter(id: id).seed == 1_388_478_581)
    #expect(strokes(id) == strokes(id))
    #expect(strokes(id) != strokes(other))
  }

  /// Letters are larger where the voice is louder, and there are none where it is silent.
  @Test func lettersGrowWithTheVoice() {
    func height(_ level: Double) -> CGFloat {
      VoiceLetter(seed: 7).strokes(line(), to: 60) { _ in level }
        .reduce(CGRect.null) { $0.union($1.path.boundingRect) }.height
    }
    #expect(height(1) > height(0.5) * 1.3)
    #expect(VoiceLetter(seed: 7).strokes(line(), to: 60) { _ in 0.2 }.isEmpty)
  }

  /// The pen lifts over a silence, and nothing is drawn across it.
  @Test func thePenLiftsOverASilence() {
    let strokes = VoiceLetter(seed: 7).strokes(line(), to: 60) { 45..<55 ~= $0 ? 0 : 1 }
    // Loops 47 to 53, past the swing of the letters around.
    let advance: CGFloat = 330 / 21.8
    let quiet = (7.9 * advance)...(13.9 * advance)
    #expect(!strokes.isEmpty)
    #expect(
      strokes.allSatisfy {
        $0.path.boundingRect.maxX < quiet.lowerBound || $0.path.boundingRect.minX > quiet.upperBound
      })
  }

  /// What is written stays as it is while more is.
  @Test func whatIsWrittenStays() {
    let all = (0..<600).map { Float(abs(sin(Double($0) / 9))) * (0.3 + Float($0) / 1200) }
    let early = Array(all[..<300])
    #expect(Array(all.evenedAsHeard()[..<300]) == early.evenedAsHeard())
    let letter = VoiceLetter(seed: 7)
    func strokes(_ levels: [Float], to end: Double) -> [VoiceLetter.Stroke] {
      let levels = levels.evenedAsHeard()
      return letter.strokes(line(), to: end) { levels.level(at: $0 * 4) }
    }
    let before = strokes(early, to: 50)
    #expect(before.count > 3)
    #expect(strokes(all, to: 60).starts(with: before.dropLast()))
  }

  /// As the last line fills, the first fades away, and then the others move up by one without a jump:
  /// no line is cut at the top.
  @Test func theLinesMoveUpAsTheLastFills() {
    let size = CGSize(width: 330, height: 150)
    func page(_ loop: Double) -> LetterPage { LetterPage(size: size, loop: loop) }
    #expect(page(0).lines.map(\.line.start) == [0])
    #expect(page(79).lines.map(\.line.start) == [0, 20, 40, 60])
    #expect(page(80).lines.map(\.line.start) == [20, 40, 60, 80])
    #expect(page(75).lines.first?.opacity == 1)
    #expect(page(77).lines.first?.opacity ?? 1 < 1)
    #expect(page(79).lines.last?.line.rect.maxY ?? 150 < 149)
    for loop in stride(from: 0.0, through: 300, by: 0.25) {
      let (now, next) = (page(loop).lines, page(loop + 0.25).lines)
      #expect(now.last?.line.rect.maxY ?? 0 <= size.height + 0.001)
      #expect(now.allSatisfy { $0.line.rect.minY > -0.001 || $0.opacity < 0.001 })
      for line in now {
        guard let same = next.first(where: { $0.line.start == line.line.start }) else { continue }
        #expect(abs(same.line.rect.minY - line.line.rect.minY) < 8)
      }
    }
    #expect(LetterPage(size: .zero, loop: 3).lines.isEmpty)
  }

  /// The loudest level is drawn as 1, but near silence isn't.
  @Test func levelsAreEvenedToTheLoudest() {
    #expect([Float]([0.3, 0.6]).evened() == [0.5, 1])
    #expect([Float]([0.1, 0.2]).evened(least: 0.4) == [0.25, 0.5])
    #expect([Float]().evened().isEmpty)
    #expect([Float](repeating: 0.1, count: 90).evenedAsHeard().allSatisfy { $0 <= 0.25 })
    #expect([Float](repeating: 0.6, count: 90).evenedAsHeard().last ?? 0 > 0.99)
  }

  @Test func aLevelIsBetweenItsNeighbours() {
    let levels: [Float] = [1, 0]
    #expect(levels.level(at: 0.25) == 0.75)
    #expect(levels.level(at: 9) == 0)
    #expect(levels.level(at: -9) == 1)
    #expect([Float]().level(at: 0) == 0)
  }
}
