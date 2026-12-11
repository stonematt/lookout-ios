import Foundation
import Testing

@testable import Lookout

struct DataAgeTests {
  /// A reading time: tests count its age on a clock they set.
  private let observedAtMs: Int64 = 1_765_465_500_000

  private func clock(after minutes: Double) -> Date {
    Date(snapshotMs: observedAtMs).addingTimeInterval(minutes * 60)
  }

  @Test func aFreshReadingSaysHowLongAgo() {
    let age = DataAge(observedAtMs: observedAtMs, now: clock(after: 5))

    #expect(!age.isStale)
    #expect(age.text == "5 m ago")
  }

  @Test func underAMinuteSaysSo() {
    #expect(DataAge(observedAtMs: observedAtMs, now: clock(after: 0.5)).text == "under 1 m ago")
  }

  @Test func theStaleLimitIsFifteenMinutes() {
    #expect(DataAge.staleAfterMs == 15 * 60_000)
    #expect(!DataAge(observedAtMs: observedAtMs, now: clock(after: 15)).isStale)
    #expect(DataAge(observedAtMs: observedAtMs, now: clock(after: 15.01)).isStale)
  }

  @Test func aStaleReadingSaysHowOld() {
    let age = DataAge(observedAtMs: observedAtMs, now: clock(after: 65))

    #expect(age.isStale)
    #expect(age.ageMs == Int64(65 * 60_000))
    #expect(age.text == "Stale: 1 h 5 m old")
  }

  @Test func theAgeKeepsCountingOnTheClock() {
    let earlier = DataAge(observedAtMs: observedAtMs, now: clock(after: 41))
    let later = DataAge(observedAtMs: observedAtMs, now: clock(after: 120))

    #expect(earlier.text == "Stale: 41 m old")
    #expect(later.text == "Stale: 2 h old")
  }

  @Test func daysOldCountsDaysAndHours() {
    #expect(
      DataAge(observedAtMs: observedAtMs, now: clock(after: 51 * 60 + 20)).text
        == "Stale: 2 d 3 h old")
  }

  @Test func noReadingYetIsStale() {
    let age = DataAge(observedAtMs: nil, now: clock(after: 0))

    #expect(age.isStale)
    #expect(age.ageMs == nil)
    #expect(age.text == "No reading yet")
  }

  @Test func aClockBehindTheReadingCountsAsNoAge() {
    let age = DataAge(observedAtMs: observedAtMs, now: clock(after: -3))

    #expect(age.ageMs == 0)
    #expect(age.text == "under 1 m ago")
  }

  @Test func theStampIsTheStationsLocalTime() throws {
    let snapshot = try SnapshotDecoder.dashboard(from: Fixtures.data("live/dashboard.json"))
    let observed = try #require(snapshot.observedAtMs)
    let zone = try #require(TimeZone.station(snapshot.station.tz))
    let stamp = Format.stamp(observed, in: zone)

    let parts = Calendar.station(zone).dateComponents(
      [.hour, .minute], from: Date(snapshotMs: observed))
    let hour = try #require(parts.hour)
    let minute = try #require(parts.minute)
    let expected =
      "\(hour % 12 == 0 ? 12 : hour % 12):\(String(format: "%02d", minute)) \(hour < 12 ? "am" : "pm")"
    #expect(stamp.hasSuffix(", \(expected)"))
  }

  // MARK: The note under the live line (#23)

  @Test func eachFailedRefreshHasItsOwnNote() {
    #expect(DataAgeNote.note(for: .unreachable) == "Offline. Showing the last saved snapshot.")
    #expect(DataAgeNote.note(for: .unreadable) == "Could not refresh")
    #expect(
      DataAgeNote.note(for: .unsupportedSchemaVersion(6))
        == "The server sends snapshot version 6, which this app cannot read.")
  }
}
