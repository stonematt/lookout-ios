import Foundation

/// The app's version and build number, read from its bundle. `project.yml` is the one place they
/// are set (`MARKETING_VERSION` and `CURRENT_PROJECT_VERSION`).
struct AppVersion {
  let version: String?
  let build: String?

  /// The running app's own.
  static let installed = AppVersion(info: Bundle.main.infoDictionary)

  init(info: [String: Any]?) {
    version = info?["CFBundleShortVersionString"] as? String
    build = info?["CFBundleVersion"] as? String
  }

  /// The version, then the build number, as TestFlight writes them: `0.1.0 (1)`.
  var text: String { "\(version ?? Format.missing) (\(build ?? Format.missing))" }
}
