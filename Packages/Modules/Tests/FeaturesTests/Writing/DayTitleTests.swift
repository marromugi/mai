import Foundation
import Testing

@testable import Features

struct DayTitleTests {
  /// The day is the one the time falls on in the time zone, written in full.
  @Test(arguments: [
    (1_797_606_000.0, "Asia/Tokyo", "2026年12月19日"),
    (0.0, "Asia/Tokyo", "1970年1月1日"),
    (0.0, "America/Los_Angeles", "1969年12月31日"),
  ])
  func theDayIsTheTimeZones(_ time: TimeInterval, _ zone: String, _ title: String) throws {
    let timeZone = try #require(TimeZone(identifier: zone))
    #expect(Date(timeIntervalSince1970: time).dayTitle(in: timeZone) == title)
  }
}
