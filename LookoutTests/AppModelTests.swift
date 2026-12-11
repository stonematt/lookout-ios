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
      choices: choices, saved: .fresh())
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

    let relaunched = AppModel(
      server: LookoutServer(transport: transport), choices: choices, saved: .fresh())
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
    let model = AppModel(
      server: LookoutServer(transport: transport), choices: .fresh(), saved: .fresh())

    await model.load()

    #expect(model.phase == .failed(.unsupportedSchemaVersion(6)))
    #expect(model.snapshot == nil)
  }

  @Test func showsAStationIndexVersionItCannotRead() async throws {
    let transport = FixtureTransport(responses: [
      "/stations": try Fixtures.data("live/stations.json") { $0["schema_version"] = 2 }
    ])
    let model = AppModel(
      server: LookoutServer(transport: transport), choices: .fresh(), saved: .fresh())

    await model.load()

    #expect(model.phase == .failed(.unsupportedSchemaVersion(2)))
  }

  @Test func showsAServerThatDoesNotAnswer() async {
    let model = AppModel(
      server: LookoutServer(transport: UnreachableTransport()), choices: .fresh(),
      saved: .fresh())

    await model.load()

    #expect(model.phase == .failed(.unreachable))
  }

  @Test func showsAServerThatAnswersWithAnError() async throws {
    let transport = FixtureTransport(responses: [
      "/stations": try Fixtures.data("live/stations.json")
    ])
    let model = AppModel(
      server: LookoutServer(transport: transport), choices: .fresh(), saved: .fresh())

    await model.load()

    #expect(model.phase == .failed(.unreadable))
  }

  // MARK: Saved snapshot and offline (#9)

  @Test func launchShowsTheSavedSnapshotBeforeTheServerAnswers() async throws {
    let choices = StationChoiceStore.fresh()
    let saved = SnapshotStore.fresh()
    let first = try liveModel(choices: choices, saved: saved)
    await first.load()
    let lastRead = try #require(first.snapshot)

    let gate = Gate()
    let relaunched = AppModel(
      server: LookoutServer(
        transport: HeldTransport(
          inner: try FixtureTransport(directory: Fixtures.liveDirectory), gate: gate)),
      choices: choices, saved: saved)
    let loading = Task { await relaunched.load() }
    await gate.untilHeld()

    #expect(relaunched.phase == .loaded(lastRead))
    #expect(relaunched.station?.mac == lastRead.station.mac)
    #expect(relaunched.refreshFailure == nil)

    await gate.release()
    await loading.value
    #expect(relaunched.phase == .loaded(lastRead))
  }

  @Test func launchWithNothingSavedShowsLoadingUntilTheServerAnswers() async throws {
    let gate = Gate()
    let model = AppModel(
      server: LookoutServer(
        transport: HeldTransport(
          inner: try FixtureTransport(directory: Fixtures.liveDirectory), gate: gate)),
      choices: .fresh(), saved: .fresh())
    let loading = Task { await model.load() }
    await gate.untilHeld()

    #expect(model.phase == .loading)

    await gate.release()
    await loading.value
    #expect(model.snapshot != nil)
  }

  @Test func offlineShowsTheLastSavedSnapshotAndSaysSo() async throws {
    let choices = StationChoiceStore.fresh()
    let saved = SnapshotStore.fresh()
    let first = try liveModel(choices: choices, saved: saved)
    await first.load()
    let station = try #require(first.stationIndex?.stations.dropFirst().first)
    await first.choose(station)
    let lastRead = try #require(first.snapshot)

    let offline = AppModel(
      server: LookoutServer(transport: UnreachableTransport()), choices: choices, saved: saved)
    await offline.load()

    #expect(offline.phase == .loaded(lastRead))
    #expect(offline.station == station)
    #expect(offline.stationIndex == first.stationIndex)
    #expect(offline.refreshFailure == .unreachable)
  }

  @Test func offlineWithNothingSavedShowsTheFailure() async throws {
    let choices = StationChoiceStore.fresh()
    let saved = SnapshotStore.fresh()
    let first = try liveModel(choices: choices, saved: saved)
    await first.load()

    let otherServer = AppModel(
      server: LookoutServer(
        baseURL: URL(string: "https://lookout.example")!, transport: UnreachableTransport()),
      choices: choices, saved: saved)
    await otherServer.load()

    #expect(otherServer.phase == .failed(.unreachable))
    #expect(otherServer.refreshFailure == nil)
  }

  @Test func offlineChoosingAStationShowsItsSavedSnapshot() async throws {
    let choices = StationChoiceStore.fresh()
    let saved = SnapshotStore.fresh()
    let first = try liveModel(choices: choices, saved: saved)
    await first.load()
    let home = try #require(first.snapshot)
    let station = try #require(first.stationIndex?.stations.dropFirst().first)
    await first.choose(station)
    await first.choose(try #require(first.stationIndex?.defaultStation))

    let offline = AppModel(
      server: LookoutServer(transport: UnreachableTransport()), choices: choices, saved: saved)
    await offline.load()
    #expect(offline.phase == .loaded(home))
    await offline.choose(station)

    #expect(offline.snapshot?.station.mac == station.mac)
    #expect(offline.refreshFailure == .unreachable)
  }

  // MARK: A refresh that fails over a saved snapshot (#23)

  @Test func aServerErrorKeepsTheSavedSnapshotAndSaysItCouldNotRefresh() async throws {
    let choices = StationChoiceStore.fresh()
    let saved = SnapshotStore.fresh()
    let first = try liveModel(choices: choices, saved: saved)
    await first.load()
    let lastRead = try #require(first.snapshot)

    let failing = AppModel(
      server: LookoutServer(transport: ServerErrorTransport()), choices: choices, saved: saved)
    await failing.load()

    #expect(failing.phase == .loaded(lastRead))
    #expect(failing.refreshFailure == .unreadable)
  }

  @Test func aServerErrorWithNothingSavedShowsTheFailure() async throws {
    let failing = AppModel(
      server: LookoutServer(transport: ServerErrorTransport()), choices: .fresh(),
      saved: .fresh())

    await failing.load()

    #expect(failing.phase == .failed(.unreadable))
    #expect(failing.refreshFailure == nil)
  }

  @Test func anUnreadableSnapshotKeepsTheSavedOne() async throws {
    let choices = StationChoiceStore.fresh()
    let saved = SnapshotStore.fresh()
    let first = try liveModel(choices: choices, saved: saved)
    await first.load()
    let lastRead = try #require(first.snapshot)

    let failing = AppModel(
      server: LookoutServer(
        transport: try liveTransport { $0.removeValue(forKey: "station") }),
      choices: choices, saved: saved)
    await failing.load()

    #expect(failing.phase == .loaded(lastRead))
    #expect(failing.refreshFailure == .unreadable)
  }

  @Test func anUnsupportedSchemaVersionKeepsTheSavedSnapshotAndSaysSo() async throws {
    let choices = StationChoiceStore.fresh()
    let saved = SnapshotStore.fresh()
    let first = try liveModel(choices: choices, saved: saved)
    await first.load()
    let lastRead = try #require(first.snapshot)

    let failing = AppModel(
      server: LookoutServer(
        transport: try liveTransport { $0["schema_version"] = 6 }),
      choices: choices, saved: saved)
    await failing.load()

    #expect(failing.phase == .loaded(lastRead))
    #expect(failing.refreshFailure == .unsupportedSchemaVersion(6))
  }

  @Test func aReadThatSucceedsClearsTheNote() async throws {
    let choices = StationChoiceStore.fresh()
    let saved = SnapshotStore.fresh()
    let first = try liveModel(choices: choices, saved: saved)
    await first.load()
    let station = try #require(first.stationIndex?.stations.dropFirst().first)
    await first.choose(station)
    await first.choose(try #require(first.stationIndex?.defaultStation))

    // The default station's dashboard fails to refresh; the other station's reads.
    let model = AppModel(
      server: LookoutServer(
        transport: try liveTransport { $0["schema_version"] = 6 }),
      choices: choices, saved: saved)
    await model.load()
    #expect(model.refreshFailure == .unsupportedSchemaVersion(6))
    await model.choose(station)

    #expect(model.snapshot?.station.mac == station.mac)
    #expect(model.refreshFailure == nil)
  }

  @Test func eachRefreshFailureHasItsOwnNote() {
    #expect(DataAgeNote.note(for: .unreachable) == "Offline. Showing the last saved snapshot.")
    #expect(DataAgeNote.note(for: .unreadable) == "Could not refresh")
    #expect(
      DataAgeNote.note(for: .unsupportedSchemaVersion(6))
        == "The server sends snapshot version 6, which this app cannot read.")
  }
}

/// The live snapshot copies served as one server, with the default station's dashboard
/// (`live/dashboard.json`) changed by `change`.
private func liveTransport(changingDashboard change: (inout [String: Any]) -> Void) throws
  -> FixtureTransport
{
  let dashboard = try Fixtures.data("live/dashboard.json", changing: change)
  let mac = try #require(
    SnapshotDecoder.stationIndex(from: Fixtures.data("live/stations.json")).defaultStation?.mac)
  return FixtureTransport(
    responses: try FixtureTransport(directory: Fixtures.liveDirectory).responses.merging([
      FixtureTransport.dashboardKey(mac: mac): dashboard
    ]) { $1 })
}

/// The live snapshot copies served as one server.
@MainActor
private func liveModel(choices: StationChoiceStore, saved: SnapshotStore = .fresh()) throws
  -> AppModel
{
  AppModel(
    server: LookoutServer(transport: try FixtureTransport(directory: Fixtures.liveDirectory)),
    choices: choices, saved: saved)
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

extension SnapshotStore {
  /// An empty store in a directory of its own under the test host's temporary directory: tests
  /// never touch the app's saved snapshots.
  static func fresh() -> SnapshotStore {
    SnapshotStore(
      directory: FileManager.default.temporaryDirectory.appending(
        path: "SnapshotStore-\(UUID().uuidString)", directoryHint: .isDirectory))
  }
}

extension ServerListStore {
  /// A fresh install's list, over a defaults suite of its own: tests never touch the app's list.
  static func fresh() -> ServerListStore {
    let suite = "ServerListTests.\(UUID().uuidString)"
    let defaults = UserDefaults(suiteName: suite)!
    defaults.removePersistentDomain(forName: suite)
    return ServerListStore(defaults: defaults)
  }
}

/// Holds every read until the test releases it, so a test can look at the app before the server
/// answers.
actor Gate {
  private var isOpen = false
  private var held: [CheckedContinuation<Void, Never>] = []
  private var watchers: [CheckedContinuation<Void, Never>] = []

  /// Waits here until `release()`.
  func pass() async {
    guard !isOpen else { return }
    await withCheckedContinuation {
      held.append($0)
      watchers.forEach { $0.resume() }
      watchers = []
    }
  }

  /// Returns once a read is held at the gate.
  func untilHeld() async {
    guard held.isEmpty else { return }
    await withCheckedContinuation { watchers.append($0) }
  }

  func release() {
    isOpen = true
    held.forEach { $0.resume() }
    held = []
  }
}

/// A server that answers like `inner`, once the gate opens.
struct HeldTransport: Transport {
  let inner: FixtureTransport
  let gate: Gate

  func get(_ url: URL) async throws -> Data {
    await gate.pass()
    return try await inner.get(url)
  }
}
