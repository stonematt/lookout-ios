import Foundation
import Testing

@testable import Lookout

struct SnapshotStoreTests {
  private let server = LookoutServer.defaultURL

  @Test func keepsASnapshotPerStation() throws {
    let store = SnapshotStore.fresh()
    let home = try Fixtures.data("live/dashboard.json")
    let other = try Fixtures.data("live/dashboard-salmon-run.json")
    let homeSnapshot = try SnapshotDecoder.dashboard(from: home)
    let otherSnapshot = try SnapshotDecoder.dashboard(from: other)

    store.saveSnapshot(home, for: homeSnapshot.station.mac, on: server)
    store.saveSnapshot(other, for: otherSnapshot.station.mac, on: server)

    #expect(store.snapshot(for: homeSnapshot.station.mac, on: server) == homeSnapshot)
    #expect(store.snapshot(for: otherSnapshot.station.mac, on: server) == otherSnapshot)
  }

  @Test func aSavedSnapshotBelongsToItsServer() throws {
    let store = SnapshotStore.fresh()
    let document = try Fixtures.data("live/dashboard.json")
    let mac = try SnapshotDecoder.dashboard(from: document).station.mac

    store.saveSnapshot(document, for: mac, on: server)

    #expect(store.snapshot(for: mac, on: URL(string: "https://lookout.example")!) == nil)
  }

  @Test func keepsTheStationIndexPerServer() throws {
    let store = SnapshotStore.fresh()
    let document = try Fixtures.data("live/stations.json")

    store.saveStationIndex(document, on: server)

    #expect(store.stationIndex(on: server) == (try SnapshotDecoder.stationIndex(from: document)))
    #expect(store.stationIndex(on: URL(string: "https://lookout.example")!) == nil)
  }

  @Test func aNewerSaveReplacesTheOlder() throws {
    let store = SnapshotStore.fresh()
    let older = try Fixtures.data("live/dashboard.json") { $0["observed_at_ms"] = 1 }
    let newer = try Fixtures.data("live/dashboard.json")
    let snapshot = try SnapshotDecoder.dashboard(from: newer)

    store.saveSnapshot(older, for: snapshot.station.mac, on: server)
    store.saveSnapshot(newer, for: snapshot.station.mac, on: server)

    #expect(store.snapshot(for: snapshot.station.mac, on: server) == snapshot)
  }

  @Test func aSavedSnapshotTheAppCanNoLongerReadIsNotShown() throws {
    let store = SnapshotStore.fresh()
    let document = try Fixtures.data("live/dashboard.json") { $0["schema_version"] = 1 }
    let mac = try SnapshotDecoder.dashboard(from: Fixtures.data("live/dashboard.json")).station.mac

    store.saveSnapshot(document, for: mac, on: server)

    #expect(store.snapshot(for: mac, on: server) == nil)
  }

  @Test func nothingSavedIsNil() {
    let store = SnapshotStore.fresh()
    #expect(store.stationIndex(on: server) == nil)
    #expect(store.snapshot(for: "any", on: server) == nil)
  }
}
