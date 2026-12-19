import Foundation

nonisolated extension Date {
  /// Its day in `timeZone` as a writing's title: 「2026年12月19日」.
  func dayTitle(in timeZone: TimeZone) -> String {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = timeZone
    let year = calendar.component(.year, from: self)
    let month = calendar.component(.month, from: self)
    let day = calendar.component(.day, from: self)
    return "\(year)年\(month)月\(day)日"
  }
}
