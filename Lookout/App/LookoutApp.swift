import SwiftUI

@main
@MainActor
struct LookoutApp: App {
  @State private var model = AppModel(server: LookoutApp.server())

  var body: some Scene {
    WindowGroup {
      // Unit tests run inside this app as their host. The host draws nothing there, so the tests
      // never read the network through it.
      if LookoutApp.isTestHost {
        Color.clear
      } else {
        OverviewView(model: model)
      }
    }
  }

  private static let isTestHost =
    ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil

  /// The server the app reads: the default Lookout server, or in a DEBUG build, the snapshot
  /// copies named by the launch argument `-LookoutFixtures <directory>`, or with `-LookoutOffline`
  /// a server that never answers, to show the offline state.
  private static func server() -> LookoutServer {
    #if DEBUG
      if CommandLine.arguments.contains("-LookoutOffline") {
        return LookoutServer(transport: UnreachableTransport())
      }
      if let path = UserDefaults.standard.string(forKey: "LookoutFixtures") {
        do {
          return LookoutServer(transport: try FixtureTransport(directory: URL(filePath: path)))
        } catch {
          preconditionFailure("-LookoutFixtures \(path) is not a readable directory: \(error)")
        }
      }
    #endif
    return LookoutServer()
  }
}
