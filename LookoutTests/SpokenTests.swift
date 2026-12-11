import Accessibility
import Foundation
import Testing

@testable import Lookout

/// What VoiceOver says for the app's numbers: each with its unit in words, never a bare value or
/// an abbreviation it would read as a word ("in") or a letter ("m").
struct SpokenTests {
  @Test func saysTemperaturesInDegrees() {
    #expect(Format.spokenDegrees(52.3) == "52 degrees")
    #expect(Format.spokenDegrees(-2.6) == "minus 3 degrees")
    #expect(Format.spokenDegrees(0.6) == "1 degree")
  }

  @Test func saysRainInInches() {
    #expect(Format.spokenInches(0.25) == "0.25 inches")
    #expect(Format.spokenInches(0) == "0.00 inches")
  }

  @Test func saysAMissingValueIsMissing() {
    #expect(Format.spokenDegrees(nil) == "missing")
    #expect(Format.spokenInches(nil) == "missing")
    #expect(Format.spokenDegrees(.nan) == "missing")
    #expect(TemperatureZoom.spokenTime(.infinity) == "missing")
  }

  @Test func saysNowAgainstUsualInDegrees() {
    #expect(
      Format.spokenNowDelta(UsualNow(hour: 22, deltaF: 12))
        == "12 degrees above usual for 10 pm")
    #expect(
      Format.spokenNowDelta(UsualNow(hour: 23, deltaF: -1)) == "1 degree below usual for 11 pm")
    #expect(Format.spokenNowDelta(UsualNow(hour: 16, deltaF: 0)) == "at usual for 4 pm")
    #expect(Format.spokenNowDelta(nil) == nil)
  }

  @Test func saysDurationsInWords() {
    #expect(DataAge.spokenDuration(30_000) == "under 1 minute")
    #expect(DataAge.spokenDuration(60_000) == "1 minute")
    #expect(DataAge.spokenDuration(41 * 60_000) == "41 minutes")
    #expect(DataAge.spokenDuration(60 * 60_000) == "1 hour")
    #expect(DataAge.spokenDuration(65 * 60_000) == "1 hour 5 minutes")
    #expect(DataAge.spokenDuration((2 * 24 + 3) * 3_600_000) == "2 days 3 hours")
    #expect(DataAge.spokenDuration(24 * 3_600_000) == "1 day")
  }

  @Test func saysTheAgeOfTheNewestReading() {
    let now = Date(timeIntervalSince1970: 2_000_000_000)
    let ms = Int64(now.timeIntervalSince1970 * 1000)
    #expect(DataAge(observedAtMs: ms - 5 * 60_000, now: now).spokenText == "5 minutes ago")
    #expect(
      DataAge(observedAtMs: ms - 38 * 3_600_000, now: now).spokenText
        == "Stale: 1 day 14 hours old")
    #expect(DataAge(observedAtMs: nil, now: now).spokenText == "No reading yet")
  }
}

/// The Overview's live line, read whole by VoiceOver.
struct DataAgeNoteSpokenTests {
  @MainActor
  @Test func readsTheStampThenTheAge() {
    let now = Date(timeIntervalSince1970: 2_000_000_000)
    let ms = Int64(now.timeIntervalSince1970 * 1000)
    let age = DataAge(observedAtMs: ms - 38 * 3_600_000, now: now)
    #expect(
      DataAgeNote.spokenLine(age, stamp: "Wed, Dec 9, 10:49 pm")
        == "Newest reading Wed, Dec 9, 10:49 pm. Stale: 1 day 14 hours old")
    #expect(DataAgeNote.spokenLine(age, stamp: nil) == "Stale: 1 day 14 hours old")
    #expect(
      DataAgeNote.spokenLine(age, stamp: Format.missing)
        == "Newest reading missing. Stale: 1 day 14 hours old")
  }
}

/// The rain tile under VoiceOver: its numbers in inches, and its chart as an audio graph of the
/// snapshot's own values.
struct RainTileSpokenTests {
  private func content(_ path: String) throws -> RainTileContent {
    RainTileContent(snapshot: try SnapshotDecoder.dashboard(from: Fixtures.data(path)))
  }

  @Test func saysTheEventTotalInInches() throws {
    let content = try content("live/dashboard.json")
    #expect(content.eventTotal == "0.24 in")
    #expect(content.spokenEventTotal == "0.24 inches")
  }

  @Test func saysAMissingLastRainIsMissing() throws {
    let data = try Fixtures.data("live/dashboard.json") { document in
      var rainNow = document["rain_now"] as! [String: Any]
      rainNow["last_rain_ms"] = NSNull()
      document["rain_now"] = rainNow
    }
    let content = RainTileContent(snapshot: try SnapshotDecoder.dashboard(from: data))
    #expect(content.spokenLastRain == "missing")
  }

  @Test func graphsTheSlotsAndTheEventTotalInInches() throws {
    let content = try content("live/dashboard.json")
    let slots = try #require(content.slots)
    let chart = try #require(content.chartDescriptor())
    #expect(chart.series.map(\.name) == ["rain each 5 min", "event total"])
    #expect(chart.series[0].dataPoints.count == slots.compactMap(\.rainIn).count)
    #expect(chart.series[1].dataPoints.count == slots.compactMap(\.totalIn).count)
    let rain = try #require(chart.yAxis as? AXNumericDataAxisDescriptor)
    #expect(rain.valueDescriptionProvider(0.24) == "0.24 inches")
    let time = try #require(chart.xAxis as? AXNumericDataAxisDescriptor)
    #expect(time.valueDescriptionProvider(slots[0].start.timeIntervalSince1970) == "7:50 pm")
  }

  @Test func graphsNothingOutsideTheNowStory() throws {
    let data = try Fixtures.data("live/dashboard.json") { document in
      var rainNow = document["rain_now"] as! [String: Any]
      rainNow["last_3_hours"] = NSNull()
      document["rain_now"] = rainNow
    }
    #expect(
      RainTileContent(snapshot: try SnapshotDecoder.dashboard(from: data)).chartDescriptor() == nil)
  }
}

/// The temperature zoom under VoiceOver: each window's range in degrees, and today's chart as an
/// audio graph of the snapshot's own values.
struct TemperatureZoomSpokenTests {
  private func zoom() throws -> TemperatureZoom {
    TemperatureZoom(try SnapshotDecoder.dashboard(from: Fixtures.data("live/dashboard.json")))
  }

  @Test func saysEachWindowsRangeInDegrees() throws {
    let rows = try zoom().rows
    let today = try #require(rows.first { $0.name == "Today" })
    #expect(today.spokenRange == "Today, 50 degrees to 55 degrees")
    let year = try #require(rows.first { $0.name == "365 days" })
    #expect(year.spokenRange == "365 days, about 26 degrees to 99 degrees")
  }

  @Test func saysAMissingWindowIsMissing() {
    let row = TemperatureZoom.Row(
      name: "7 days", kind: .window, low: nil, q1: nil, q3: nil, high: nil, prorated: false)
    #expect(row.spokenRange == "7 days, missing")
  }

  @Test func graphsTodayAgainstTheUsualBand() throws {
    let zoom = try zoom()
    let chart = zoom.todayChartDescriptor()
    #expect(
      chart.series.map(\.name) == [
        "today", "usual median", "usual band, lower edge", "usual band, upper edge",
      ])
    #expect(chart.series[0].dataPoints.count == zoom.today.count)
    let degrees = try #require(chart.yAxis as? AXNumericDataAxisDescriptor)
    #expect(degrees.valueDescriptionProvider(52.4) == "52 degrees")
  }

  @Test func saysTheHourAsAClockTime() {
    #expect(TemperatureZoom.spokenTime(0) == "midnight")
    #expect(TemperatureZoom.spokenTime(13.25) == "1:15 pm")
    #expect(TemperatureZoom.spokenTime(12) == "noon")
    #expect(TemperatureZoom.spokenTime(0.5) == "12:30 am")
  }
}
