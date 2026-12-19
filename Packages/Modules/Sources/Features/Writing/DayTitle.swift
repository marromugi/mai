import Foundation

nonisolated extension Date {
  /// Its day in `timeZone` as a writing's title: 「2026年12月19日」.
  func dayTitle(in timeZone: TimeZone = .current) -> String {
    formatted(
      Date.FormatStyle(
        locale: Locale(identifier: "ja_JP"), calendar: Calendar(identifier: .gregorian),
        timeZone: timeZone
      )
      .year().month().day())
  }
}
