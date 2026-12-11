import SwiftUI

@main
@MainActor
struct LookoutApp: App {
  @State private var model = LookoutApp.model()

  var body: some Scene {
    WindowGroup {
      // Unit tests run inside this app as their host. The host draws nothing there, so the tests
      // never read the network through it.
      if LookoutApp.isTestHost {
        Color.clear
      } else {
        OverviewView(model: model, isShowingSettings: LookoutApp.opensSettingsAtLaunch)
      }
    }
  }

  private static let isTestHost =
    ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil

  /// The app's state, opening the server that was open at the last launch.
  private static func model() -> AppModel {
    let servers = ServerListStore()
    return AppModel(
      server: LookoutServer(baseURL: servers.current, transport: transport()), servers: servers)
  }

  /// How the app reads a server: the network, or in a DEBUG build, the snapshot copies named by
  /// the launch argument `-LookoutFixtures <directory>` (served for every server address), or with
  /// `-LookoutOffline` a server that never answers, to show the offline state, or with
  /// `-LookoutServerError` a server that answers every read with a 500, to show "Could not
  /// refresh".
  private static func transport() -> any Transport {
    #if DEBUG
      if CommandLine.arguments.contains("-LookoutOffline") {
        return UnreachableTransport()
      }
      if CommandLine.arguments.contains("-LookoutServerError") {
        return ServerErrorTransport()
      }
      if let path = UserDefaults.standard.string(forKey: "LookoutFixtures") {
        do {
          return try FixtureTransport(directory: URL(filePath: path))
        } catch {
          preconditionFailure("-LookoutFixtures \(path) is not a readable directory: \(error)")
        }
      }
    #endif
    return URLSessionTransport()
  }

  /// A DEBUG build opens Settings at launch with `-LookoutSettings YES`, so the simulator reaches
  /// it without a tap.
  private static var opensSettingsAtLaunch: Bool {
    #if DEBUG
      UserDefaults.standard.bool(forKey: "LookoutSettings")
    #else
      false
    #endif
  }
}
