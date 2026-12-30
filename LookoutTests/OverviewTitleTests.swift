import Foundation
import Testing

@testable import Lookout

/// The Overview's title is never empty: an empty large title stays collapsed on the first launch,
/// and iOS then fades the live line under the nav bar (#37).
@MainActor
struct OverviewTitleTests {
  @Test func theTitleIsTheAppsNameBeforeTheFirstLoad() throws {
    let model = model(transport: try FixtureTransport(directory: Fixtures.liveDirectory))

    #expect(OverviewView.title(for: model) == "Lookout")
  }

  @Test func theTitleIsTheStationsNameOnceItIsKnown() async throws {
    let model = model(transport: try FixtureTransport(directory: Fixtures.liveDirectory))

    await model.load()

    let station = try #require(model.station)
    #expect(OverviewView.title(for: model) == station.name)
  }

  @Test func theTitleIsTheAppsNameWhenTheFirstLoadFails() async {
    let model = model(transport: UnreachableTransport())

    await model.load()

    #expect(OverviewView.title(for: model) == "Lookout")
  }

  @Test func theTitleIsTheAppsNameWhileAnotherServerOpens() async throws {
    let other = try #require(URL(string: "https://lookout.example.org"))
    let servers = ServerListStore.fresh()
    servers.save([LookoutServer.defaultURL, other])
    let gate = Gate()
    let model = AppModel(
      server: LookoutServer(
        transport: OneServerHeld(
          held: other, inner: try FixtureTransport(directory: Fixtures.liveDirectory), gate: gate)),
      choices: .fresh(), saved: .fresh(), servers: servers)
    await model.load()
    #expect(OverviewView.title(for: model) != "Lookout")

    let opening = Task { await model.switch(to: other) }
    await gate.untilHeld()
    #expect(OverviewView.title(for: model) == "Lookout")

    await gate.release()
    await opening.value
    let station = try #require(model.station)
    #expect(OverviewView.title(for: model) == station.name)
  }

  /// A model with no station choice and nothing saved, as on the first launch.
  private func model(transport: any Transport) -> AppModel {
    AppModel(server: LookoutServer(transport: transport), choices: .fresh(), saved: .fresh())
  }
}

/// Servers that all answer like `inner`, except `held`, which answers once the gate opens.
private struct OneServerHeld: Transport {
  let held: URL
  let inner: FixtureTransport
  let gate: Gate

  func get(_ url: URL) async throws -> Data {
    if url.host() == held.host() { await gate.pass() }
    return try await inner.get(url)
  }
}
