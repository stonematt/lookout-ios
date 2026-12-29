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

  /// A model with no station choice and nothing saved, as on the first launch.
  private func model(transport: any Transport) -> AppModel {
    AppModel(server: LookoutServer(transport: transport), choices: .fresh(), saved: .fresh())
  }
}
