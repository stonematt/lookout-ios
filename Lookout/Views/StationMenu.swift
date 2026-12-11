import SwiftUI

/// The station menu: a pull-down in the nav bar that lists the stations of the current server's
/// station index, in its order, with the current station checked. Picking one hands it to
/// `choose`. Below the stations, the Server submenu lists the servers in the server list, the open
/// one checked; picking one hands it to `open`, so switching servers never needs Settings.
struct StationMenu: View {
  let stations: [Station]
  let current: Station?
  /// The server list, in its order, and the open server.
  let servers: [URL]
  let currentServer: URL
  /// Each listed server's station count, where its station index was read.
  let stationCounts: [URL: Int]
  let choose: (Station) -> Void
  let open: (URL) -> Void

  var body: some View {
    Menu {
      // An inline picker in a menu is the iOS idiom for "one of these": it checks the current
      // row, and VoiceOver reads that row as selected.
      Picker("Stations", selection: selection) {
        ForEach(stations, id: \.mac) { station in
          Text(Self.name(of: station)).tag(station.mac)
        }
      }
      .pickerStyle(.inline)
      Menu {
        Picker("Servers", selection: serverSelection) {
          ForEach(servers, id: \.self) { server in
            // A menu row shows a second Text as its subtitle.
            VStack {
              Text(Format.server(server))
              if let count = stationCounts[server] { Text(Format.stations(count)) }
            }
            .tag(server)
          }
        }
        .pickerStyle(.inline)
      } label: {
        Text("Server")
        Text(Format.server(currentServer))
      }
    } label: {
      Image(systemName: "chevron.up.chevron.down")
    }
    .accessibilityLabel("Station")
    .accessibilityValue(current.map(Self.name(of:)) ?? "")
    // Never disabled: with no station index (a server that has not answered), the Server submenu
    // is the way back to a server that does.
  }

  /// A station's name as the station index spells it. A station the index leaves unnamed is told
  /// apart by the end of its MAC, in the web's words (`web/src/header.ts`).
  static func name(of station: Station) -> String {
    station.name ?? "Unnamed station …\(station.mac.suffix(5))"
  }

  /// Picks the listed station with this MAC, as a tap on its row does.
  func pick(mac: String) {
    if let station = stations.first(where: { $0.mac == mac }) { choose(station) }
  }

  /// Opens the listed server `url`, as a tap on its row in the Server submenu does.
  func pick(server url: URL) {
    if url != currentServer, servers.contains(url) { open(url) }
  }

  private var serverSelection: Binding<URL> {
    Binding(get: { currentServer }, set: { pick(server: $0) })
  }

  private var selection: Binding<String> {
    // A closure, not `pick(mac:)` passed by name: Swift 6.3 (Xcode 26) crashes emitting the
    // thunk for the method reference.
    Binding(get: { current?.mac ?? "" }, set: { pick(mac: $0) })
  }
}
