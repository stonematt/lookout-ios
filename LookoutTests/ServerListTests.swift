import Foundation
import Testing

@testable import Lookout

/// The server list (#10): adding a server only once it answers with a station index, removing one,
/// keeping the list across launches, and switching servers.
@MainActor
struct ServerListTests {
  private let other = URL(string: "https://lookout.example.org")!

  // MARK: The list

  @Test func aFreshInstallListsTheDefaultServer() throws {
    let model = try liveModel(servers: .fresh())

    #expect(model.servers == [URL(string: "https://lookout.stonecover.com")!])
    #expect(ServerListStore.fresh().current == LookoutServer.defaultURL)
  }

  @Test func theListSurvivesARelaunch() async throws {
    let servers = ServerListStore.fresh()
    let first = try liveModel(servers: servers)
    try await first.add("https://lookout.example.org")

    let relaunched = try liveModel(servers: servers)

    #expect(relaunched.servers == [LookoutServer.defaultURL, other])
  }

  // MARK: Adding

  @Test func aServerThatAnswersWithAStationIndexIsAdded() async throws {
    let index = try SnapshotDecoder.stationIndex(from: Fixtures.data("live/stations.json"))
    let model = try liveModel(servers: .fresh())

    let added = try await model.add("https://lookout.example.org")

    #expect(added == other)
    #expect(model.servers == [LookoutServer.defaultURL, other])
    #expect(model.stationCounts[other] == index.stations.count)
    #expect(model.server.baseURL == LookoutServer.defaultURL)
  }

  @Test func aServerThatAnswersWithSomethingElseIsNotAdded() async throws {
    // A real Lookout document, but a dashboard snapshot where the station index should be.
    let model = model(
      transport: FixtureTransport(responses: ["/stations": try Fixtures.data("live/dashboard.json")]
      ))

    await #expect(throws: AddServerFailure.notAStationIndex) {
      try await model.add("https://lookout.example.org")
    }
    #expect(model.servers == [LookoutServer.defaultURL])
  }

  @Test func aServerThatDoesNotAnswerIsNotAdded() async throws {
    let model = model(transport: UnreachableTransport())

    await #expect(throws: AddServerFailure.unreachable) {
      try await model.add("https://lookout.example.org")
    }
    #expect(model.servers == [LookoutServer.defaultURL])
    // Spec #3 story 4: the friend sees that the app could not read a station index there.
    #expect(
      String(SettingsView.words(for: .unreachable).characters).hasPrefix(
        "Could not read a station index from this address."))
  }

  @Test func aServerThatAnswersWithAnErrorIsNotAdded() async throws {
    let model = model(transport: FixtureTransport(responses: [:]))

    await #expect(throws: AddServerFailure.notAStationIndex) {
      try await model.add("https://lookout.example.org")
    }
    #expect(model.servers == [LookoutServer.defaultURL])
  }

  @Test func aStationIndexVersionTheAppCannotReadIsNotAdded() async throws {
    let model = model(
      transport: FixtureTransport(responses: [
        "/stations": try Fixtures.data("live/stations.json") { $0["schema_version"] = 2 }
      ]))

    await #expect(throws: AddServerFailure.unsupportedSchemaVersion(2)) {
      try await model.add("https://lookout.example.org")
    }
    #expect(model.servers == [LookoutServer.defaultURL])
  }

  @Test func anHTTPAddressIsRefusedWithoutAReadAndSaysWhy() async throws {
    // A read would fail as unreachable: the refusal comes before any read.
    let model = model(transport: UnreachableTransport())

    await #expect(throws: AddServerFailure.notHTTPS) {
      try await model.add("http://lookout.example.org")
    }
    #expect(model.servers == [LookoutServer.defaultURL])
    #expect(model.stationCounts[other] == nil)
    #expect(String(SettingsView.words(for: .notHTTPS).characters).contains("https://"))
  }

  @Test func aListedServerIsNotAddedTwice() async throws {
    let model = try liveModel(servers: .fresh())

    await #expect(throws: AddServerFailure.alreadyListed) {
      try await model.add("lookout.stonecover.com/")
    }
    #expect(model.servers == [LookoutServer.defaultURL])
  }

  @Test(arguments: [
    ("lookout.example.org", "https://lookout.example.org"),
    ("  https://Lookout.Example.org/  ", "https://lookout.example.org"),
    (
      "HTTPS://lookout.example.org/station-board?x=1#top",
      "https://lookout.example.org/station-board"
    ),
    ("https://reader:secret@lookout.example.org:8443/", "https://lookout.example.org:8443"),
  ])
  func anAddressBecomesTheServersBaseURL(typed: String, base: String) throws {
    #expect(try ServerAddress.parse(typed) == URL(string: base)!)
  }

  @Test(arguments: ["", "   ", "ftp://lookout.example.org", "https://", "not an address"])
  func textThatIsNotAnAddressIsRefused(typed: String) {
    #expect(throws: AddServerFailure.notAnAddress) { try ServerAddress.parse(typed) }
  }

  // MARK: Removing

  @Test func removingAServerDropsItFromTheList() async throws {
    let servers = ServerListStore.fresh()
    let model = try liveModel(servers: servers)
    try await model.add("https://lookout.example.org")

    model.remove(other)

    #expect(model.servers == [LookoutServer.defaultURL])
    #expect(servers.servers == [LookoutServer.defaultURL])
  }

  @Test func theOpenServerCannotBeRemovedSoOneAlwaysStays() async throws {
    let model = try liveModel(servers: .fresh())

    model.remove(LookoutServer.defaultURL)

    #expect(model.servers == [LookoutServer.defaultURL])
  }

  // MARK: Switching

  @Test func switchingOpensTheOtherServersDefaultStation() async throws {
    let model = try liveModel(servers: .fresh())
    await model.load()
    try await model.add("https://lookout.example.org")

    await model.switch(to: other)

    #expect(model.server.baseURL == other)
    #expect(model.station == model.stationIndex?.defaultStation)
    #expect(model.snapshot?.station.mac == model.stationIndex?.defaultStation?.mac)
  }

  @Test func eachServerOpensOnItsLastStationWithItsSavedSnapshotWhileTheNewOneLoads() async throws {
    let choices = StationChoiceStore.fresh()
    let saved = SnapshotStore.fresh()
    let servers = ServerListStore.fresh()
    let first = try liveModel(choices: choices, saved: saved, servers: servers)
    await first.load()
    try await first.add("https://lookout.example.org")
    await first.switch(to: other)
    let salmonRun = try SnapshotDecoder.dashboard(
      from: Fixtures.data("live/dashboard-salmon-run.json"))
    let station = try #require(
      first.stationIndex?.stations.first { $0.mac == salmonRun.station.mac })
    await first.choose(station)
    await first.switch(to: LookoutServer.defaultURL)
    #expect(first.station == first.stationIndex?.defaultStation)

    // The same phone, its server reads held, so the saved state is all it can show.
    let gate = Gate()
    let held = AppModel(
      server: LookoutServer(
        transport: HeldTransport(
          inner: try FixtureTransport(directory: Fixtures.liveDirectory), gate: gate)),
      choices: choices, saved: saved, servers: servers)
    let switching = Task { await held.switch(to: other) }
    await gate.untilHeld()

    #expect(held.server.baseURL == other)
    #expect(held.station == station)
    #expect(held.phase == .loaded(salmonRun))

    await gate.release()
    await switching.value
    #expect(held.phase == .loaded(salmonRun))
  }

  @Test func theOpenServerSurvivesARelaunch() async throws {
    let servers = ServerListStore.fresh()
    let first = try liveModel(servers: servers)
    try await first.add("https://lookout.example.org")
    await first.switch(to: other)

    #expect(servers.current == other)
  }

  @Test func aReadFromTheServerLeftNeverDrawsOverTheServerSwitchedTo() async throws {
    let saved = SnapshotStore.fresh()
    let servers = ServerListStore.fresh()
    servers.save([LookoutServer.defaultURL, other])
    let gate = Gate()
    let model = AppModel(
      server: LookoutServer(
        transport: HeldTransport(
          inner: try FixtureTransport(directory: Fixtures.liveDirectory), gate: gate)),
      choices: .fresh(), saved: saved, servers: servers)
    let leaving = Task { await model.load() }
    await gate.untilHeld()

    let switching = Task { await model.switch(to: other) }
    await gate.release()
    await leaving.value
    await switching.value

    #expect(model.server.baseURL == other)
    #expect(model.snapshot != nil)
    #expect(saved.stationIndex(on: LookoutServer.defaultURL) != nil)
    #expect(saved.stationIndex(on: other) != nil)
  }

  @Test func aServerNoLongerListedIsNotOpenedAtLaunch() async throws {
    let servers = ServerListStore.fresh()
    let first = try liveModel(servers: servers)
    try await first.add("https://lookout.example.org")
    await first.switch(to: other)
    servers.save([LookoutServer.defaultURL])

    #expect(servers.current == LookoutServer.defaultURL)
  }

  @Test func switchingBackWhileTheFirstReadIsHeldStillLoads() async throws {
    let servers = ServerListStore.fresh()
    servers.save([LookoutServer.defaultURL, other])
    let gate = Gate()
    let model = AppModel(
      server: LookoutServer(
        transport: HeldTransport(
          inner: try FixtureTransport(directory: Fixtures.liveDirectory), gate: gate)),
      choices: .fresh(), saved: .fresh(), servers: servers)
    let first = Task { await model.load() }
    await gate.untilHeld()

    // Away and back while the first read is still held: the last switch must load for itself.
    let away = Task { await model.switch(to: other) }
    let back = Task { await model.switch(to: LookoutServer.defaultURL) }
    await gate.release()
    await first.value
    await away.value
    await back.value

    #expect(model.server.baseURL == LookoutServer.defaultURL)
    #expect(model.snapshot?.station.mac == model.stationIndex?.defaultStation?.mac)
  }

  // MARK: Helpers

  private func liveModel(
    choices: StationChoiceStore = .fresh(), saved: SnapshotStore = .fresh(),
    servers: ServerListStore
  ) throws -> AppModel {
    AppModel(
      server: LookoutServer(transport: try FixtureTransport(directory: Fixtures.liveDirectory)),
      choices: choices, saved: saved, servers: servers)
  }

  private func model(transport: any Transport) -> AppModel {
    AppModel(
      server: LookoutServer(transport: transport), choices: .fresh(), saved: .fresh(),
      servers: .fresh())
  }
}
