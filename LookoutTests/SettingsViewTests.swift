import Foundation
import Testing

@testable import Lookout

/// The privacy policy link in Settings (#34).
@MainActor
struct SettingsViewTests {
  /// The policy covers the app, so the address is fixed and does not follow the open server.
  @Test func thePrivacyPolicyIsThePublishedPage() {
    #expect(
      SettingsView.privacyPolicy.absoluteString == "https://lookout.stonecover.com/privacy")
  }
}
