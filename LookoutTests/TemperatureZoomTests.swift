import Foundation
import SwiftUI
import Testing

@testable import Lookout

struct TemperatureZoomTests {
  private func zoom(_ path: String) throws -> TemperatureZoom {
    TemperatureZoom(try SnapshotDecoder.dashboard(from: Fixtures.data(path)))
  }

  @Test func listsTheUsualRangeTheShownWindowsAndTheWholeRecordInOrder() throws {
    let zoom = try zoom("live/dashboard.json")
    #expect(
      zoom.rows.map(\.name) == [
        "Usual today", "Today", "Yesterday", "7 days", "30 days", "90 days", "365 days",
        "Full history",
      ])
  }

  @Test func drawsEachWindowWithTheSnapshotsValues() throws {
    let snapshot = try SnapshotDecoder.dashboard(from: Fixtures.data("live/dashboard.json"))
    let zoom = TemperatureZoom(snapshot)
    let context = snapshot.temperatureContext
    let windows = zoom.rows.filter { $0.kind == .window }
    #expect(windows.count == context.periods.count + 1)
    for (row, period) in zip(windows, context.periods + [context.fullHistory!]) {
      #expect(row.low == period.low)
      #expect(row.q1 == period.q1)
      #expect(row.q3 == period.q3)
      #expect(row.high == period.high)
    }
    let usual = try #require(zoom.rows.first)
    #expect(usual.kind == .usual)
    #expect(usual.low == context.tenDays.last?.usualLow)
    #expect(usual.high == context.tenDays.last?.usualHigh)
  }

  @Test func marksAProratedWindow() throws {
    let zoom = try zoom("live/dashboard.json")
    #expect(zoom.rows.first { $0.name == "90 days" }?.prorated == true)
    #expect(zoom.rows.first { $0.name == "Today" }?.prorated == false)
  }

  @Test func hidesAWindowTheRecordIsNotDeepEnoughFor() throws {
    let zoom = try zoom("live/dashboard-salmon-run.json")
    #expect(!zoom.rows.map(\.name).contains("90 days"))
    #expect(!zoom.rows.map(\.name).contains("365 days"))
    #expect(zoom.rows.map(\.name).contains("Full history"))
  }

  @Test func keepsAnInvalidWindowMissing() throws {
    let zoom = try zoom("golden/snapshots/dry.dashboard.json")
    let today = try #require(zoom.rows.first { $0.name == "Today" })
    #expect(today.low == nil && today.high == nil)
    #expect(zoom.rows.first { $0.name == "Full history" }?.high == nil)
    #expect(zoom.position == nil)
  }

  @Test func placesNowInTheWholeRecordAsTheSnapshotSays() throws {
    let zoom = try zoom("live/dashboard.json")
    #expect(zoom.now == 52.3)
    #expect(zoom.position == "inside")
  }

  @Test func drawsTheUsualBandByHour() throws {
    let zoom = try zoom("live/dashboard.json")
    #expect(zoom.band.count == 24)
    #expect(zoom.band.first == TemperatureZoom.BandHour(x: 0.5, q1: 35.4, q3: 45.7, median: 39.4))
    #expect(zoom.bandLabel == "Usual, this week in 2025, 2024, 2023 and 2022")
  }

  @Test func labelsABandOfRecentDays() throws {
    #expect(
      try zoom("live/dashboard-salmon-run.json").bandLabel.hasPrefix(
        "Usual, your last"))
    #expect(
      try zoom("golden/snapshots/dry.dashboard.json").bandLabel.hasPrefix("Median, your last"))
  }

  @Test func drawsTodayFromTheRibbonSlotsOfTheSnapshotsToday() throws {
    let zoom = try zoom("live/dashboard.json")
    // Today, 2026-12-09 in Los Angeles, runs from midnight to the 10:45 pm slot.
    #expect(zoom.today.count == 92)
    #expect(zoom.today.first?.x == 0)
    #expect(zoom.today.allSatisfy { (0..<24).contains($0.x) })
    #expect(zoom.today.last?.temperature == 52.3)
    let nowHour = try #require(zoom.nowHour)
    #expect(abs(nowHour - (22 + 49.0 / 60)) < 0.001)
  }

  @Test func breaksTodaysLineAtASlotWithNoReading() throws {
    let data = try Fixtures.data("live/dashboard.json") { document in
      var ribbon = document["condition_ribbon"] as! [String: Any]
      var temperatures = ribbon["temperature_f"] as! [Any]
      temperatures[150] = NSNull()  // a slot in the afternoon of the snapshot's today
      ribbon["temperature_f"] = temperatures
      document["condition_ribbon"] = ribbon
    }
    let zoom = TemperatureZoom(try SnapshotDecoder.dashboard(from: data))
    #expect(zoom.today.count == 91)
    #expect(Set(zoom.today.map(\.segment)).count == 2)
  }

  @Test func setsTheWindowsAxisToWholeTensAroundEveryValue() throws {
    let zoom = try zoom("live/dashboard.json")
    // The Full history runs 14.7° to 102.4°.
    #expect(zoom.windowsDomain == 10...110)
  }

  @Test func drawsNoNowDotForAReadingFromBeforeToday() throws {
    let data = try Fixtures.data("live/dashboard.json") { document in
      var context = document["temperature_context"] as! [String: Any]
      context["now_ms"] = 1_796_800_000_000  // 2026-12-08, the day before the snapshot's today
      document["temperature_context"] = context
    }
    let zoom = TemperatureZoom(try SnapshotDecoder.dashboard(from: data))
    #expect(zoom.nowHour == nil)
  }

  @MainActor
  @Test(arguments: Fixtures.liveDashboards + Fixtures.goldenDashboards)
  func drawsTheZoomFromEverySnapshotCopy(path: String) throws {
    let snapshot = try SnapshotDecoder.dashboard(from: Fixtures.data(path))
    for size in [DynamicTypeSize.large, .accessibility5] {
      let renderer = ImageRenderer(
        content: TemperatureZoomBody(snapshot: snapshot)
          .environment(\.dynamicTypeSize, size)
          .frame(width: 393))
      let image = try #require(renderer.uiImage)
      #expect(image.size.height > 400)
    }
  }
}
