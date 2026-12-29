import Foundation
import Testing

@testable import Lookout

/// The version and build number Settings shows, so a problem report can name the build.
struct AppVersionTests {
  private let version = AppVersion(info: [
    "CFBundleShortVersionString": "0.2.0", "CFBundleVersion": "14",
  ])

  @Test func showsTheVersionThenTheBuildNumber() {
    #expect(version.text == "0.2.0 (14)")
  }

  @Test func saysTheVersionAndTheBuildNumberAsOnePhrase() {
    #expect(version.spokenText == "Version 0.2.0, build 14")
  }

  @Test func showsAMissingValueAsMissing() {
    let noBuild = AppVersion(info: ["CFBundleShortVersionString": "0.2.0"])
    #expect(noBuild.text == "0.2.0 (—)")
    #expect(noBuild.spokenText == "Version 0.2.0, build missing")
    #expect(AppVersion(info: nil).text == "— (—)")
  }

  /// These tests run inside the app, so the main bundle is the built app's.
  @Test func theBuiltAppCarriesBothValues() {
    #expect(AppVersion.installed.version != nil)
    #expect(AppVersion.installed.build != nil)
  }
}
