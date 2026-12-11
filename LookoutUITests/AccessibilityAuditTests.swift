import XCTest

/// Xcode's accessibility audit over each screen of the first release, drawn from the snapshot
/// copies (the DEBUG launch arguments in CONTRIBUTING), so it never reads the network.
@MainActor
final class AccessibilityAuditTests: XCTestCase {
  /// The live snapshot copies, read by the simulator from this checkout.
  private static let fixtures = URL(filePath: #filePath)
    .deletingLastPathComponent().deletingLastPathComponent()
    .appending(path: "LookoutTests/Fixtures/live").path()

  override func setUp() async throws {
    continueAfterFailure = true
  }

  private func launch(_ arguments: [String] = []) -> XCUIApplication {
    let app = XCUIApplication()
    app.launchArguments = ["-LookoutFixtures", Self.fixtures] + arguments
    app.launch()
    return app
  }

  /// Audits every screen element except the system's own nav bar buttons. Those are system
  /// chrome: iOS draws them at a fixed size and shows them large in the Large Content Viewer
  /// rather than with Dynamic Type, and their glass sets their contrast, so the audit's Dynamic
  /// Type and contrast checks report the system's button, not the app's.
  ///
  /// With `systemGreyText`, it also passes the system's grey text that only nearly meets the
  /// contrast check: Settings is a stock grouped list in the system's colours (CONTRIBUTING,
  /// "Design"), and its section headers, footers and subtitles take the system's secondary grey.
  private func audit(_ app: XCUIApplication, systemGreyText: Bool = false) throws {
    let bar = app.navigationBars.firstMatch.frame
    try app.performAccessibilityAudit { issue in
      if systemGreyText, issue.compactDescription == "Contrast nearly passed" { return true }
      guard let element = issue.element else { return false }
      return element.elementType == .button && bar.contains(element.frame)
    }
  }

  func testOverview() throws {
    let app = launch()
    XCTAssertTrue(app.buttons["Settings"].waitForExistence(timeout: 10))
    try audit(app)
  }

  func testTemperatureZoom() throws {
    let app = launch(["-LookoutTemperatureZoom", "YES"])
    XCTAssertTrue(app.navigationBars["Temperature"].waitForExistence(timeout: 10))
    try audit(app)
  }

  func testSettings() throws {
    let app = launch(["-LookoutSettings", "YES"])
    XCTAssertTrue(app.navigationBars["Settings"].waitForExistence(timeout: 10))
    try audit(app, systemGreyText: true)
  }
}
