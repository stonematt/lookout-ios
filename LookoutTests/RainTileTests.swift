import Foundation
import SwiftUI
import Testing

@testable import Lookout

/// The rain tile, drawn from the snapshot copies with and without an open rain event.
@MainActor
struct RainTileTests {
  private func snapshot(_ path: String) throws -> DashboardSnapshot {
    try SnapshotDecoder.dashboard(from: Fixtures.data(path))
  }

  /// The live Lookout Post copy with its open event closed: no `active_rain_event` and no open
  /// curve, as Lookout publishes once the catalog closes the event. `rain_now` still holds it.
  private func liveWithoutOpenEvent() throws -> DashboardSnapshot {
    try SnapshotDecoder.dashboard(
      from: Fixtures.data("live/dashboard.json") { document in
        document["active_rain_event"] = NSNull()
        var events = document["rain_events"] as! [String: Any]
        events["open_curve"] = NSNull()
        document["rain_events"] = events
      })
  }

  @Test func decodesTheOpenEventAndItsCurve() throws {
    let snapshot = try snapshot("live/dashboard.json")
    #expect(snapshot.rainNow.raining == false)
    #expect(snapshot.rainNow.lastRainMs == 1_796_874_900_000)
    #expect(snapshot.rainNow.eventTotalIn == 0.24)
    let curve = try #require(snapshot.rainEvents.openCurve)
    #expect(curve.tMs.count == 185)
    #expect(curve.eventIn.count == curve.tMs.count)
    #expect(curve.gapMinutes.count == curve.tMs.count)
  }

  @Test func decodesASnapshotWithNoEvent() throws {
    let snapshot = try snapshot("golden/snapshots/dry.dashboard.json")
    #expect(snapshot.rainEvents.openCurve == nil)
    #expect(snapshot.rainNow.eventTotalIn == nil)
    #expect(snapshot.rainNow.lastRainMs == 1_763_398_500_000)
  }

  @Test func showsTheOpenEventAfterRainStopped() throws {
    let content = RainTileContent(snapshot: try snapshot("live/dashboard.json"))
    #expect(content.kicker == "Rain")
    #expect(content.eventTotal == "0.24 in")
    #expect(content.lastRainLabel == "rain stopped")
    #expect(content.lastRain == "7:55 pm")
    let curve = try #require(content.curve)
    #expect(curve.last?.inches == 0.24)
    #expect(curve.last?.date == Date(snapshotMs: 1_796_885_340_000))
    #expect(Set(curve.map(\.segment)).count == 2, "the one gap over 10 minutes breaks the line")
    #expect(content.stationHour(curve.last!.date) == 22, "the axis reads station-local hours")
  }

  @Test func showsTheOpenEventWhileRaining() throws {
    let content = RainTileContent(snapshot: try snapshot("golden/snapshots/raining.dashboard.json"))
    #expect(content.kicker == "Raining")
    #expect(content.eventTotal == "0.30 in")
    #expect(content.lastRainLabel == "last rain")
    #expect(content.lastRain == "4:25 pm")
    #expect(content.curve?.last?.inches == 0.3)
  }

  @Test func showsAnEndedEventWithoutACurve() throws {
    let content = RainTileContent(snapshot: try liveWithoutOpenEvent())
    #expect(content.eventTotal == "0.24 in")
    #expect(content.lastRain == "7:55 pm")
    #expect(content.curve == nil)
  }

  @Test func keepsTheEventTotalMissingOutsideTheNowStory() throws {
    let content = RainTileContent(snapshot: try snapshot("golden/snapshots/dry.dashboard.json"))
    #expect(content.kicker == "Rain")
    #expect(content.eventTotal == Format.missing)
    #expect(content.lastRainLabel == "last rain")
    #expect(content.lastRain == "Nov 17, 8:55 am")
    #expect(content.curve == nil)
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

  @Test func breaksTheLineAtAReadingWithNoValue() throws {
    let data = try Fixtures.data("live/dashboard.json") { document in
      var events = document["rain_events"] as! [String: Any]
      var curve = events["open_curve"] as! [String: Any]
      var eventIn = curve["event_in"] as! [Any]
      eventIn[10] = NSNull()
      curve["event_in"] = eventIn
      events["open_curve"] = curve
      document["rain_events"] = events
    }
    let content = RainTileContent(snapshot: try SnapshotDecoder.dashboard(from: data))
    let curve = try #require(content.curve)
    #expect(curve.count == 184, "the missing reading is not drawn")
    #expect(curve[9].segment != curve[10].segment, "and the line does not bridge it")
  }

  @Test func keepsLastRainMissingInAnUnknownTimeZone() throws {
    let data = try Fixtures.data("live/dashboard.json") { document in
      var station = document["station"] as! [String: Any]
      station["tz"] = "Not/AZone"
      document["station"] = station
    }
    let content = RainTileContent(snapshot: try SnapshotDecoder.dashboard(from: data))
    #expect(content.lastRain == Format.missing)
    #expect(content.stationHour(Date(snapshotMs: 1_796_885_340_000)) == nil)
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

  @Test func drawsWithoutAnOpenEvent() throws {
    #expect(render(try liveWithoutOpenEvent(), size: .large) != nil)
  }

  private func render(_ snapshot: DashboardSnapshot, size: DynamicTypeSize) -> UIImage? {
    let renderer = ImageRenderer(
      content: RainTile(snapshot: snapshot)
        .frame(width: 361)
        .environment(\.dynamicTypeSize, size))
    return renderer.uiImage
  }
}
