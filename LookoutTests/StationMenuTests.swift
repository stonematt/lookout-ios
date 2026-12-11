import Foundation
import Testing

@testable import Lookout

@MainActor
struct StationMenuTests {
  @Test func listsEveryStationInIndexOrderWithNamesUnchanged() throws {
    let index = try SnapshotDecoder.stationIndex(from: Fixtures.data("live/stations.json"))
    let menu = StationMenu(stations: index.stations, current: index.defaultStation) { _ in }

    #expect(menu.names == index.stations.map(\.name))
  }

  @Test func namesAnUnnamedStationByTheEndOfItsMACAsTheWebDoes() throws {
    let index = try SnapshotDecoder.stationIndex(
      from: Fixtures.data("live/stations.json") {
        var stations = $0["stations"] as! [[String: Any]]
        stations[0]["name"] = NSNull()
        $0["stations"] = stations
      })
    let station = try #require(index.defaultStation)

    #expect(StationMenu.name(of: station) == "Unnamed station …\(station.mac.suffix(5))")
  }

  @Test func pickingAStationHandsItOn() throws {
    let index = try SnapshotDecoder.stationIndex(from: Fixtures.data("live/stations.json"))
    var picked: Station?
    let menu = StationMenu(stations: index.stations, current: index.defaultStation) {
      picked = $0
    }
    let last = try #require(index.stations.last)

    menu.pick(mac: last.mac)

    #expect(picked == last)
  }
}
