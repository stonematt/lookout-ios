import Foundation
import Testing

@testable import Lookout

@MainActor
struct AppModelTests {
  @Test func loadsTheDefaultStationsSnapshot() async throws {
    let index = try SnapshotDecoder.stationIndex(from: Fixtures.data("live/stations.json"))
    let model = try liveModel(choices: .fresh())

    await model.load()

    #expect(model.stationIndex == index)
    #expect(model.station == index.stations.first)
    #expect(model.snapshot?.station.mac == index.stations.first?.mac)
  }

  @Test func listsTheStationIndexForTheMenu() async throws {
    let index = try SnapshotDecoder.stationIndex(from: Fixtures.data("live/stations.json"))
    let model = try liveModel(choices: .fresh())

    await model.load()

    #expect(model.stationIndex?.stations == index.stations)
  }

  @Test func pickingAStationLoadsItsSnapshot() async throws {
    let model = try liveModel(choices: .fresh())
    await model.load()
    let salmonRun = try SnapshotDecoder.dashboard(
      from: Fixtures.data("live/dashboard-salmon-run.json"))
    let station = try #require(
      model.stationIndex?.stations.first { $0.mac == salmonRun.station.mac })

    await model.choose(station)

    #expect(model.station == station)
    #expect(model.snapshot == salmonRun)
  }

  @Test func theLastChoiceSurvivesARelaunch() async throws {
    let choices = StationChoiceStore.fresh()
    let first = try liveModel(choices: choices)
    await first.load()
    let station = try #require(first.stationIndex?.stations.last)
    await first.choose(station)

    let relaunched = try liveModel(choices: choices)
    await relaunched.load()

    #expect(relaunched.station == station)
  }

  @Test func theLastChoiceBelongsToItsServer() async throws {
    let choices = StationChoiceStore.fresh()
    let first = try liveModel(choices: choices)
    await first.load()
    await first.choose(try #require(first.stationIndex?.stations.last))

    let otherServer = AppModel(
      server: LookoutServer(
        baseURL: URL(string: "https://lookout.example")!,
        transport: try FixtureTransport(directory: Fixtures.liveDirectory)),
      choices: choices)
    await otherServer.load()

    #expect(otherServer.station == otherServer.stationIndex?.defaultStation)
  }

  @Test func aChoiceTheIndexNoLongerListsOpensTheDefaultStation() async throws {
    let choices = StationChoiceStore.fresh()
    let first = try liveModel(choices: choices)
    await first.load()
    let dropped = try #require(first.stationIndex?.stations.last)
    await first.choose(dropped)
    let transport = FixtureTransport(
      responses: try FixtureTransport(directory: Fixtures.liveDirectory).responses.merging([
        "/stations": try Fixtures.data("live/stations.json") {
          $0["stations"] = ($0["stations"] as! [Any]).dropLast().map { $0 }
        }
      ]) { $1 })

    let relaunched = AppModel(server: LookoutServer(transport: transport), choices: choices)
    await relaunched.load()

    #expect(relaunched.station != dropped)
    #expect(relaunched.station == relaunched.stationIndex?.defaultStation)
  }

  @Test func pickingAStationWithoutASnapshotShowsTheFailureForIt() async throws {
    let model = try liveModel(choices: .fresh())
    await model.load()
    // The live index lists four stations; the copies hold dashboards for the first two.
    let station = try #require(model.stationIndex?.stations.last)

    await model.choose(station)

    #expect(model.station == station)
    #expect(model.phase == .failed(.unreadable))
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
    let model = AppModel(server: LookoutServer(transport: transport), choices: .fresh())

    await model.load()

    #expect(model.phase == .failed(.unsupportedSchemaVersion(6)))
    #expect(model.snapshot == nil)
  }

  @Test func showsAStationIndexVersionItCannotRead() async throws {
    let transport = FixtureTransport(responses: [
      "/stations": try Fixtures.data("live/stations.json") { $0["schema_version"] = 2 }
    ])
    let model = AppModel(server: LookoutServer(transport: transport), choices: .fresh())

    await model.load()

    #expect(model.phase == .failed(.unsupportedSchemaVersion(2)))
  }

  @Test func showsAServerThatDoesNotAnswer() async {
    let model = AppModel(
      server: LookoutServer(transport: UnreachableTransport()), choices: .fresh())

    await model.load()

    #expect(model.phase == .failed(.unreachable))
  }

  @Test func showsAServerThatAnswersWithAnError() async throws {
    let transport = FixtureTransport(responses: [
      "/stations": try Fixtures.data("live/stations.json")
    ])
    let model = AppModel(server: LookoutServer(transport: transport), choices: .fresh())

    await model.load()

    #expect(model.phase == .failed(.unreadable))
  }
}

/// The live snapshot copies served as one server.
@MainActor
private func liveModel(choices: StationChoiceStore) throws -> AppModel {
  AppModel(
    server: LookoutServer(transport: try FixtureTransport(directory: Fixtures.liveDirectory)),
    choices: choices)
}

extension StationChoiceStore {
  /// A store with no choice in it, over a defaults suite of its own: tests never touch the app's
  /// standard defaults.
  static func fresh() -> StationChoiceStore {
    let suite = "AppModelTests.\(UUID().uuidString)"
    let defaults = UserDefaults(suiteName: suite)!
    defaults.removePersistentDomain(forName: suite)
    return StationChoiceStore(defaults: defaults)
  }
}

/// A server that never answers, as when the phone is offline.
private struct UnreachableTransport: Transport {
  func get(_ url: URL) async throws -> Data { throw TransportError.unreachable }
}
