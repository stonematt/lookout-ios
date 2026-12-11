import SwiftUI

/// The station menu: a pull-down in the nav bar that lists the stations of the current server's
/// station index, in its order, with the current station checked. Picking one hands it to
/// `choose`. The server list (#10) adds its Server submenu below the stations.
struct StationMenu: View {
  let stations: [Station]
  let current: Station?
  let choose: (Station) -> Void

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
    } label: {
      Image(systemName: "chevron.up.chevron.down")
    }
    .accessibilityLabel("Station")
    .accessibilityValue(current.map(Self.name(of:)) ?? "")
    .disabled(stations.isEmpty)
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

  private var selection: Binding<String> {
    // A closure, not `pick(mac:)` passed by name: Swift 6.3 (Xcode 26) crashes emitting the
    // thunk for the method reference.
    Binding(get: { current?.mac ?? "" }, set: { pick(mac: $0) })
  }
}
