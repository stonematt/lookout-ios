import Foundation

/// Where the app keeps the list of Lookout servers the reader has added, and which one is open,
/// so both survive a relaunch. A fresh install lists only `LookoutServer.defaultURL`.
///
/// The one place the list is stored. Widgets (the second release) will read it, so it must move
/// into an App Group container, which an app and its widget extension both read. In the app's
/// Swift, only `init` changes, because nothing else reads these defaults. The whole move:
/// 1. Pick the App Group id (`group.` plus the confirmed bundle id).
/// 2. Add the `com.apple.security.application-groups` entitlement with that id to the app and the
///    widget targets in `project.yml`.
/// 3. Sign both with Matt's team: an App Group needs a team that can register one, and the team
///    ID stays out of the repo (CONTRIBUTING, "Run on your iPhone").
/// 4. Pass `UserDefaults(suiteName: <group id>)` here, and copy the standard defaults' list over
///    once.
/// 5. In `PrivacyInfo.xcprivacy`, add reason `1C8F.1` (defaults shared within an App Group) and
///    keep `CA92.1` for the standard defaults. Give the widget target a manifest too, and change
///    the reasons `BundleDeclarationsTests` expects: its tests pass on the old manifest until then.
/// Until then the list stays in the app's standard defaults. The test gate and CI build unsigned,
/// so those builds carry no entitlement.
struct ServerListStore {
  private let defaults: UserDefaults

  /// A store over `defaults`. The app uses the standard defaults; tests pass their own suite.
  init(defaults: UserDefaults = .standard) {
    self.defaults = defaults
  }

  /// The servers in the order they were added. Never empty: with none saved, the default server.
  var servers: [URL] {
    let saved = (defaults.stringArray(forKey: Self.serversKey) ?? []).compactMap(URL.init(string:))
    return saved.isEmpty ? [LookoutServer.defaultURL] : saved
  }

  /// The server open at the last launch, if it is still listed; else the first listed.
  var current: URL {
    let list = servers
    let saved = defaults.string(forKey: Self.currentKey).flatMap(URL.init(string:))
    return saved.flatMap { list.contains($0) ? $0 : nil } ?? list[0]
  }

  /// Keeps `servers` as the list. An empty list is not kept: the list always holds one server.
  func save(_ servers: [URL]) {
    guard !servers.isEmpty else { return }
    defaults.set(servers.map(\.absoluteString), forKey: Self.serversKey)
  }

  /// Keeps `server` as the one open.
  func open(_ server: URL) {
    defaults.set(server.absoluteString, forKey: Self.currentKey)
  }

  private static let serversKey = "servers"
  private static let currentKey = "currentServer"
}
