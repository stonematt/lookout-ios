import Foundation

/// Where the app keeps the station a reader last chose, so the choice survives a relaunch.
///
/// The choice is kept per server, keyed by the server's base URL, and names the station by the
/// MAC the station index gave it. A server list (#10) keeps one choice for each server.
struct StationChoiceStore {
  private let defaults: UserDefaults

  /// A store over `defaults`. The app uses the standard defaults; tests pass their own suite.
  init(defaults: UserDefaults = .standard) {
    self.defaults = defaults
  }

  /// The MAC of the station last chosen on `server`, if one was chosen.
  func lastStation(on server: URL) -> String? {
    defaults.string(forKey: Self.key(for: server))
  }

  /// Keeps `station` as the last choice on `server`.
  func remember(_ station: Station, on server: URL) {
    defaults.set(station.mac, forKey: Self.key(for: server))
  }

  private static func key(for server: URL) -> String {
    "lastStation \(server.absoluteString)"
  }
}
