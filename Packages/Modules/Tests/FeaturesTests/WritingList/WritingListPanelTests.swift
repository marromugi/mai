import SnapshotTesting
import SwiftUI
import Testing
import UIKit

@testable import Features

/// The list placed as a panel in a frame 320 points wide.
@MainActor
struct WritingListPanelTests {
  private let rows = [
    WritingRow(
      id: UUID(sample: 1), title: "パンを焼く日", characterCount: 1920,
      updated: Date(timeIntervalSince1970: 300)),
    WritingRow(
      id: UUID(sample: 2), title: "ものすごく長すぎて入りきらない名前ですよものすごく長すぎて入りきらない名前ですよ",
      characterCount: 12480, updated: Date(timeIntervalSince1970: 200)),
    WritingRow(
      id: UUID(sample: 3), title: "朝", characterCount: 312,
      updated: Date(timeIntervalSince1970: 100)),
  ]

  @Test func panel() {
    assertPanel(.light)
  }

  @Test func panelInDarkMode() {
    assertPanel(.dark)
  }

  @Test func aTapOnARowOpensThatRow() throws {
    var opened: [WritingRow] = []
    let page = hostedRows(.panel(open: rows[0].id), open: { opened.append($0) })
    let row = try #require(
      elements(under: page.view).first { $0.accessibilityLabel?.contains("朝") == true })
    #expect(row.accessibilityActivate())
    #expect(opened == [rows[2]])
  }

  @Test func aTapOnNewWritingCreates() throws {
    var created = 0
    let page = hosted(create: { created += 1 })
    #expect(try #require(element(labelled: "新しい文書", under: page.view)).accessibilityActivate())
    #expect(created == 1)
  }

  @Test func aTapOnSettingsOpensSettings() throws {
    var settingsOpened = 0
    let page = hosted(openSettings: { settingsOpened += 1 })
    #expect(try #require(element(labelled: "設定", under: page.view)).accessibilityActivate())
    #expect(settingsOpened == 1)
  }

  /// Only the row of the writing the panel is over is marked selected; on the page none is.
  @Test func onlyTheOpenWritingsRowIsSelected() {
    #expect(selectedRows(.panel(open: rows[0].id)) == ["パンを焼く日"])
    #expect(selectedRows(.panel(open: nil)) == [])
    #expect(selectedRows(.page) == [])
  }

  /// The titles of the rows marked selected, with the list placed as `placement`.
  private func selectedRows(_ placement: WritingListPlacement) -> [String] {
    elements(under: hostedRows(placement).view)
      .filter { $0.accessibilityTraits.contains(.selected) }
      .compactMap { element in
        rows.first { element.accessibilityLabel?.contains($0.title) == true }?.title
      }
  }

  /// The rows alone, 320 points wide. Under the list's scroll view a row is no accessibility
  /// element in a test's window, so nothing there can press it.
  private func hostedRows(
    _ placement: WritingListPlacement, open: @escaping (WritingRow) -> Void = { _ in }
  ) -> HostedPage {
    HostedPage(
      WritingListPage(
        rows: rows, order: .newestFirst, width: 320, placement: placement, open: open))
  }

  private func hosted(
    create: @escaping () -> Void = {}, openSettings: @escaping () -> Void = {}
  ) -> HostedPage {
    HostedPage(
      WritingListView(
        rows: rows, placement: .panel(open: rows[0].id), open: { _ in }, create: create,
        openSettings: openSettings
      )
      .frame(width: 320, height: 600))
  }

  /// The panel 320 × 480, over the first row's writing, 16 points in from the edges of the page's
  /// background.
  private func assertPanel(_ style: UIUserInterfaceStyle, testName: String = #function) {
    let suite = "WritingListPanelTests.\(testName)"
    guard let store = UserDefaults(suiteName: suite) else {
      preconditionFailure("The defaults suite \(suite) can't be opened.")
    }
    store.removePersistentDomain(forName: suite)
    assertSnapshot(
      of: WritingListView(
        rows: rows, placement: .panel(open: rows[0].id), open: { _ in }, openSettings: {}
      )
      .defaultAppStorage(store)
      .frame(width: 320, height: 480)
      .padding(16)
      .background(Color.palette(\.background)),
      as: .image(
        precision: 1, perceptualPrecision: 0.995, layout: .sizeThatFits,
        traits: UITraitCollection(userInterfaceStyle: style)),
      testName: testName)
  }
}
