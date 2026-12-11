import Foundation
import Testing

@testable import Lookout

@MainActor
struct StationMenuTests {
  @Test func showsEachStationNameAsTheIndexSpellsIt() throws {
    let index = try SnapshotDecoder.stationIndex(from: Fixtures.data("live/stations.json"))

    #expect(index.stations.map(StationMenu.name(of:)) == index.stations.map(\.name))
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
    let menu = StationMenu(
      stations: index.stations, current: index.defaultStation, servers: [LookoutServer.defaultURL],
      currentServer: LookoutServer.defaultURL, stationCounts: [:], choose: { picked = $0 },
      open: { _ in })
    let last = try #require(index.stations.last)

    menu.pick(mac: last.mac)

    #expect(picked == last)
  }

  @Test func pickingAnotherServerOpensIt() {
    let other = URL(string: "https://lookout.example.org")!
    var opened: [URL] = []
    let menu = StationMenu(
      stations: [], current: nil, servers: [LookoutServer.defaultURL, other],
      currentServer: LookoutServer.defaultURL, stationCounts: [:], choose: { _ in },
      open: { opened.append($0) })

    menu.pick(server: LookoutServer.defaultURL)
    menu.pick(server: other)

    #expect(opened == [other])
  }
}
