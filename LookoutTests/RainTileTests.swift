import Foundation
import SwiftUI
import Testing

@testable import Lookout

/// The rain tile, drawn from the snapshot copies with the now story's chart (`last_3_hours`)
/// present and with it null.
@MainActor
struct RainTileTests {
  private func snapshot(_ path: String) throws -> DashboardSnapshot {
    try SnapshotDecoder.dashboard(from: Fixtures.data(path))
  }

  /// A real copy with one value of its `last_3_hours` changed.
  private func live(_ change: @escaping (inout [String: Any]) -> Void) throws -> DashboardSnapshot {
    try SnapshotDecoder.dashboard(
      from: Fixtures.data("live/dashboard.json") { document in
        var rainNow = document["rain_now"] as! [String: Any]
        var story = rainNow["last_3_hours"] as! [String: Any]
        change(&story)
        rainNow["last_3_hours"] = story
        document["rain_now"] = rainNow
      })
  }

  /// The live Lookout Post copy with `last_3_hours` null, the event still in `rain_now`.
  private func liveWithoutTheChart() throws -> DashboardSnapshot {
    try SnapshotDecoder.dashboard(
      from: Fixtures.data("live/dashboard.json") { document in
        var rainNow = document["rain_now"] as! [String: Any]
        rainNow["last_3_hours"] = NSNull()
        document["rain_now"] = rainNow
      })
  }

  @Test func decodesTheNowStorysChart() throws {
    let snapshot = try snapshot("live/dashboard.json")
    #expect(snapshot.rainNow.raining == false)
    #expect(snapshot.rainNow.lastRainMs == 1_796_874_900_000)
    #expect(snapshot.rainNow.eventTotalIn == 0.24)
    let story = try #require(snapshot.rainNow.last3Hours)
    #expect(story.startMs == 1_796_874_600_000)
    #expect(story.slotMinutes == 5)
    #expect(story.rainIn.count == 36)
    #expect(story.totalIn.count == 36)
  }

  @Test func decodesNoChartOutsideTheNowStory() throws {
    let snapshot = try snapshot("golden/snapshots/dry.dashboard.json")
    #expect(snapshot.rainNow.last3Hours == nil)
    #expect(snapshot.rainNow.eventTotalIn == nil)
    #expect(snapshot.rainNow.lastRainMs == 1_763_398_500_000)
  }

  @Test func drawsTheLastThreeHoursAfterRainStopped() throws {
    let content = RainTileContent(snapshot: try snapshot("live/dashboard.json"))
    #expect(content.kicker == "Rain")
    #expect(content.eventTotal == "0.24 in")
    #expect(content.lastRainLabel == "rain stopped")
    #expect(content.lastRain == "7:55 pm")
    let slots = try #require(content.slots)
    #expect(slots.count == 36)
    #expect(slots.first?.start == Date(snapshotMs: 1_796_874_600_000))
    #expect(slots.last?.end == Date(snapshotMs: 1_796_874_600_000 + 180 * 60_000))
    #expect(content.bars.map(\.rainIn) == [0.01], "the one slot that rained draws the one bar")
    #expect(content.line.count == 36)
    #expect(Set(content.line.map(\.run)).count == 1)
    #expect(content.now == slots.last, "the line ends in the now dot")
    #expect(content.now?.totalIn == 0.24)
    #expect(content.clock(slots[0].start) == "7:50 pm", "the axis reads station time")
    #expect(content.legend == ["rain each 5 min", "event total"])
    #expect(
      content.chartDescription == "Rain each 5 minutes and the event total, last 3 hours")
  }

  @Test func drawsTheLastThreeHoursWhileRaining() throws {
    let content = RainTileContent(snapshot: try snapshot("golden/snapshots/raining.dashboard.json"))
    #expect(content.kicker == "Raining")
    #expect(content.eventTotal == "0.30 in")
    #expect(content.lastRainLabel == "last rain")
    #expect(content.lastRain == "4:25 pm")
    let slots = try #require(content.slots)
    #expect(slots[30...34].allSatisfy { $0.rainIn == nil }, "slots with no reading stay missing")
    #expect(content.bars.count == 25, "and draw no bar")
    #expect(!content.bars.contains { $0.rainIn == nil })
    #expect(content.line.count == 30, "the line starts where the event's total does")
    #expect(Set(content.line.map(\.run)).count == 1)
    #expect(content.now?.totalIn == 0.3)
  }

  @Test func breaksTheLineAtASlotWithNoTotal() throws {
    let content = RainTileContent(
      snapshot: try live { story in
        var totals = story["total_in"] as! [Any]
        totals[20] = NSNull()
        story["total_in"] = totals
      })
    let slots = try #require(content.slots)
    #expect(content.line.count == 35, "the missing total is not drawn")
    #expect(slots[19].run != slots[21].run, "and the line does not bridge it")
  }

  @Test func drawsNoNowDotWithoutTheLastTotal() throws {
    let content = RainTileContent(
      snapshot: try live { story in
        var totals = story["total_in"] as! [Any]
        totals[35] = NSNull()
        story["total_in"] = totals
      })
    #expect(content.now == nil)
    #expect(content.line.count == 35)
  }

  @Test func drawsNoChartOutsideTheNowStory() throws {
    let content = RainTileContent(snapshot: try snapshot("golden/snapshots/dry.dashboard.json"))
    #expect(content.kicker == "Rain")
    #expect(content.eventTotal == Format.missing)
    #expect(content.lastRainLabel == "last rain")
    #expect(content.lastRain == "Nov 17, 8:55 am")
    #expect(content.slots == nil)
    #expect(content.bars.isEmpty)
    #expect(content.line.isEmpty)
    #expect(content.now == nil)
    #expect(content.legend == nil)
  }

  @Test func keepsItsNumbersWithoutTheChart() throws {
    let content = RainTileContent(snapshot: try liveWithoutTheChart())
    #expect(content.slots == nil)
    #expect(content.eventTotal == "0.24 in")
    #expect(content.lastRainLabel == "rain stopped")
    #expect(content.lastRain == "7:55 pm")
  }

  @Test func keepsAMissingLastRainMissing() throws {
    let data = try Fixtures.data("golden/snapshots/dry.dashboard.json") { document in
      var rainNow = document["rain_now"] as! [String: Any]
      rainNow["last_rain_ms"] = NSNull()
      document["rain_now"] = rainNow
    }
    let content = RainTileContent(snapshot: try SnapshotDecoder.dashboard(from: data))
    #expect(content.lastRainLabel == "last rain")
    #expect(content.lastRain == Format.missing)
  }

  @Test func keepsTimesMissingInAnUnknownTimeZone() throws {
    let data = try Fixtures.data("live/dashboard.json") { document in
      var station = document["station"] as! [String: Any]
      station["tz"] = "Not/AZone"
      document["station"] = station
    }
    let content = RainTileContent(snapshot: try SnapshotDecoder.dashboard(from: data))
    #expect(content.lastRain == Format.missing)
    #expect(content.clock(Date(snapshotMs: 1_796_874_600_000)) == Format.missing)
  }

  @Test(arguments: [
    "live/dashboard.json", "golden/snapshots/raining.dashboard.json",
    "golden/snapshots/dry.dashboard.json",
  ])
  func drawsAtTheLargestTextSize(path: String) throws {
    let snapshot = try snapshot(path)
    let regular = try #require(render(snapshot, size: .large))
    let largest = try #require(render(snapshot, size: .accessibility5))
    #expect(largest.size.width == regular.size.width)
    #expect(largest.size.height > regular.size.height, "large text reflows taller, not wider")
  }

  @Test func drawsShorterWithoutTheChart() throws {
    let withChart = try #require(render(try snapshot("live/dashboard.json"), size: .large))
    let without = try #require(render(try liveWithoutTheChart(), size: .large))
    #expect(without.size.height < withChart.size.height)
  }

  private func render(_ snapshot: DashboardSnapshot, size: DynamicTypeSize) -> UIImage? {
    let renderer = ImageRenderer(
      content: RainTile(snapshot: snapshot)
        .frame(width: 361)
        .environment(\.dynamicTypeSize, size))
    return renderer.uiImage
  }
}
