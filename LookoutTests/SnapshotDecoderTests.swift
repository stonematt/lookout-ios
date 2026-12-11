import Foundation
import Testing

@testable import Lookout

struct SnapshotDecoderTests {
  @Test(arguments: Fixtures.liveDashboards + Fixtures.goldenDashboards)
  func decodesEveryDashboardCopy(path: String) throws {
    let snapshot = try SnapshotDecoder.dashboard(from: Fixtures.data(path))
    #expect(SnapshotDecoder.dashboardSchemaVersions.contains(snapshot.schemaVersion))
    #expect(!snapshot.station.mac.isEmpty)
    #expect(snapshot.temperatureContext.today != nil)
  }

  @Test func readsTheNowTileValuesOfTheLiveSnapshot() throws {
    let snapshot = try SnapshotDecoder.dashboard(from: Fixtures.data("live/dashboard.json"))
    #expect(snapshot.schemaVersion == 5)
    #expect(snapshot.station.name == "lookout post")
    #expect(snapshot.current.temperatureF == 52.3)
    #expect(snapshot.current.rainTodayIn == 0.25)
    #expect(snapshot.temperatureContext.today?.high == 55.4)
    #expect(snapshot.temperatureContext.today?.low == 49.5)
    #expect(snapshot.temperatureContext.usualBand?.nowDelta == UsualNow(hour: 22, deltaF: 12))
  }

  @Test func keepsANullReadingMissing() throws {
    let snapshot = try SnapshotDecoder.dashboard(
      from: Fixtures.data("golden/snapshots/dry.dashboard.json"))
    #expect(snapshot.current.rainTodayIn == nil)
  }

  @Test func ignoresUnknownFields() throws {
    let data = try Fixtures.data("live/dashboard.json") { document in
      document["a_field_from_a_later_lookout"] = ["nested": [1, 2, 3]]
      var current = document["current"] as! [String: Any]
      current["new_reading_f"] = 1.5
      document["current"] = current
    }
    let snapshot = try SnapshotDecoder.dashboard(from: data)
    #expect(snapshot.current.temperatureF == 52.3)
  }

  @Test func readsTheLastSchemaVersion() throws {
    let data = try Fixtures.data("live/dashboard.json") { $0["schema_version"] = 4 }
    #expect(try SnapshotDecoder.dashboard(from: data).schemaVersion == 4)
  }

  @Test(arguments: [3, 6, 99])
  func refusesASchemaVersionItCannotRead(version: Int) throws {
    let data = try Fixtures.data("live/dashboard.json") { $0["schema_version"] = version }
    #expect(throws: SnapshotError.unsupportedSchemaVersion(version)) {
      try SnapshotDecoder.dashboard(from: data)
    }
  }

  @Test func refusesASnapshotMissingARequiredBlock() throws {
    let data = try Fixtures.data("live/dashboard.json") {
      $0.removeValue(forKey: "temperature_context")
    }
    #expect {
      try SnapshotDecoder.dashboard(from: data)
    } throws: { error in
      if case SnapshotError.unreadable = error { true } else { false }
    }
  }

  @Test func refusesAnotherKindOfDocument() throws {
    #expect(throws: SnapshotError.wrongKind("context")) {
      try SnapshotDecoder.dashboard(from: Fixtures.data("golden/snapshots/raining.context.json"))
    }
    #expect(throws: SnapshotError.wrongKind(nil)) {
      try SnapshotDecoder.dashboard(from: Data(#"{"error": "no such station"}"#.utf8))
    }
  }

  @Test func refusesADocumentThatIsNotJSON() {
    #expect(throws: SnapshotError.unreadable("not a Lookout document")) {
      try SnapshotDecoder.dashboard(from: Data("<html>".utf8))
    }
  }

  @Test func refusesASnapshotWithNoSchemaVersion() throws {
    let data = try Fixtures.data("live/dashboard.json") { $0.removeValue(forKey: "schema_version") }
    #expect(throws: SnapshotError.unreadable("no schema_version")) {
      try SnapshotDecoder.dashboard(from: data)
    }
  }

  @Test func refusesASchemaVersionThatIsNotANumber() throws {
    let data = try Fixtures.data("live/dashboard.json") { $0["schema_version"] = "5" }
    #expect(throws: SnapshotError.unreadable("not a Lookout document")) {
      try SnapshotDecoder.dashboard(from: data)
    }
  }

  @Test(arguments: ["live/stations.json"] + Fixtures.goldenStationIndexes)
  func decodesEveryStationIndexCopy(path: String) throws {
    let index = try SnapshotDecoder.stationIndex(from: Fixtures.data(path))
    #expect(index.defaultStation == index.stations.first)
    #expect(index.stations.allSatisfy { !$0.mac.isEmpty })
  }

  @Test func keepsTheStationIndexOrderAndSpelling() throws {
    let index = try SnapshotDecoder.stationIndex(from: Fixtures.data("live/stations.json"))
    #expect(index.stations.map(\.name) == ["lookout post", "salmon run", "SISUTL - WX", "Kestrel"])
  }

  @Test func refusesAnEmptyStationIndex() throws {
    let data = try Fixtures.data("live/stations.json") { $0["stations"] = [Any]() }
    #expect(throws: SnapshotError.unreadable("station index is empty")) {
      try SnapshotDecoder.stationIndex(from: data)
    }
  }

  @Test func refusesAStationIndexVersionItCannotRead() throws {
    let data = try Fixtures.data("live/stations.json") { $0["schema_version"] = 2 }
    #expect(throws: SnapshotError.unsupportedSchemaVersion(2)) {
      try SnapshotDecoder.stationIndex(from: data)
    }
  }
}
