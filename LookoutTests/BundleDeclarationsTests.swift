import Foundation
import Testing

/// What the built app carries for Apple and for the font's license. The tests run inside the app,
/// so `Bundle.main` is the app as built: a project change that drops one of these fails here.
struct BundleDeclarationsTests {
  @Test func privacyManifestDeclaresOnlyUserDefaultsReadByTheAppItself() throws {
    let manifest = try privacyManifest()
    let declared = try #require(manifest["NSPrivacyAccessedAPITypes"] as? [[String: Any]])
    try #require(declared.count == 1)
    #expect(
      declared[0]["NSPrivacyAccessedAPIType"] as? String
        == "NSPrivacyAccessedAPICategoryUserDefaults")
    #expect(declared[0]["NSPrivacyAccessedAPITypeReasons"] as? [String] == ["CA92.1"])
  }

  @Test func privacyManifestDeclaresNoTracking() throws {
    let manifest = try privacyManifest()
    #expect(manifest["NSPrivacyTracking"] as? Bool == false)
    #expect(manifest["NSPrivacyTrackingDomains"] as? [String] == [])
  }

  @Test func privacyManifestDeclaresNoCollectedData() throws {
    let collected = try #require(
      try privacyManifest()["NSPrivacyCollectedDataTypes"] as? [[String: Any]])
    #expect(collected.isEmpty)
  }

  @Test func declaresNoNonExemptEncryption() {
    let declared = Bundle.main.object(forInfoDictionaryKey: "ITSAppUsesNonExemptEncryption")
    #expect(declared as? Bool == false)
  }

  @Test func shipsTheLexendLicenseBesideTheFont() throws {
    let font = try #require(Bundle.main.url(forResource: "Lexend-wght", withExtension: "ttf"))
    let license = font.deletingLastPathComponent().appending(path: "OFL.txt")
    let text = try String(contentsOf: license, encoding: .utf8)
    #expect(text.contains("The Lexend Project Authors"))
    #expect(text.contains("SIL OPEN FONT LICENSE Version 1.1"))
  }

  private func privacyManifest() throws -> [String: Any] {
    let file = try #require(
      Bundle.main.url(forResource: "PrivacyInfo", withExtension: "xcprivacy"))
    let plist = try PropertyListSerialization.propertyList(
      from: Data(contentsOf: file), format: nil)
    return try #require(plist as? [String: Any])
  }
}
