import Foundation
import Testing

@testable import Lookout

@MainActor
struct AppModelTests {
  @Test func loadsTheDefaultStationsSnapshot() async throws {
    let index = try SnapshotDecoder.stationIndex(from: Fixtures.data("live/stations.json"))
    let model = AppModel(
      server: LookoutServer(transport: try FixtureTransport(directory: Fixtures.liveDirectory)))

    await model.load()

    #expect(model.stationIndex == index)
    #expect(model.station == index.stations.first)
    #expect(model.snapshot?.station.mac == index.stations.first?.mac)
  }

  @Test func readsTheCurrentPaths() async throws {
    let index = try SnapshotDecoder.stationIndex(from: Fixtures.data("live/stations.json"))
    let station = try #require(index.defaultStation)
    let server = LookoutServer(transport: FixtureTransport(responses: [:]))
    #expect(server.stationIndexURL.absoluteString == "https://lookout.stonecover.com/stations")
    #expect(
      server.dashboardURL(for: station).absoluteString
        == "https://lookout.stonecover.com/dashboard?station=\(station.mac)")
  }

  @Test func showsAnUnreadableVersionAsItsOwnState() async throws {
    let index = try SnapshotDecoder.stationIndex(from: Fixtures.data("live/stations.json"))
    let mac = try #require(index.defaultStation?.mac)
    let transport = FixtureTransport(responses: [
      "/stations": try Fixtures.data("live/stations.json"),
      FixtureTransport.dashboardKey(mac: mac): try Fixtures.data("live/dashboard.json") {
        $0["schema_version"] = 6
      },
    ])
    let model = AppModel(server: LookoutServer(transport: transport))

    await model.load()

    #expect(model.phase == .failed(.unsupportedSchemaVersion(6)))
    #expect(model.snapshot == nil)
  }

  @Test func showsAStationIndexVersionItCannotRead() async throws {
    let transport = FixtureTransport(responses: [
      "/stations": try Fixtures.data("live/stations.json") { $0["schema_version"] = 2 }
    ])
    let model = AppModel(server: LookoutServer(transport: transport))

    await model.load()

    #expect(model.phase == .failed(.unsupportedSchemaVersion(2)))
  }

  @Test func showsAServerThatDoesNotAnswer() async {
    let model = AppModel(server: LookoutServer(transport: UnreachableTransport()))

    await model.load()

    #expect(model.phase == .failed(.unreachable))
  }

  @Test func showsAServerThatAnswersWithAnError() async throws {
    let transport = FixtureTransport(responses: [
      "/stations": try Fixtures.data("live/stations.json")
    ])
    let model = AppModel(server: LookoutServer(transport: transport))

    await model.load()

    #expect(model.phase == .failed(.unreadable))
  }
}

/// A server that never answers, as when the phone is offline.
private struct UnreachableTransport: Transport {
  func get(_ url: URL) async throws -> Data { throw TransportError.unreachable }
}
