import XCTest

/// Xcode's accessibility audit over each screen of the first release, drawn from the snapshot
/// copies (the DEBUG launch arguments in CONTRIBUTING), so it never reads the network.
@MainActor
final class AccessibilityAuditTests: XCTestCase {
  /// The live snapshot copies, read by the simulator from this checkout.
  private static let fixtures = URL(filePath: #filePath)
    .deletingLastPathComponent().deletingLastPathComponent()
    .appending(path: "LookoutTests/Fixtures/live").path(percentEncoded: false)

  override func setUp() async throws {
    continueAfterFailure = true
  }

  /// The text sizes each screen is audited at: the default, and the largest accessibility size.
  /// A launch argument sets the app's size, whatever the simulator's setting.
  private static let textSizes = [
    "UICTContentSizeCategoryL", "UICTContentSizeCategoryAccessibilityXXXL",
  ]

  private func launch(
    _ arguments: [String] = [], size: String, fixtures: Bool = true
  ) -> XCUIApplication {
    let app = XCUIApplication()
    app.launchArguments =
      (fixtures ? ["-LookoutFixtures", Self.fixtures] : []) + arguments
      + ["-UIPreferredContentSizeCategoryName", size]
    app.launch()
    return app
  }

  /// Audits every screen element except the system's own nav bar buttons. Those are system
  /// chrome: iOS draws them at a fixed size and shows them large in the Large Content Viewer
  /// rather than with Dynamic Type, and their glass sets their contrast, so the audit's Dynamic
  /// Type and contrast checks report the system's button, not the app's.
  ///
  /// With `systemColours`, it also passes every contrast issue: Settings is a stock grouped list
  /// in the system's colours (CONTRIBUTING, "Design") and the app picks none of them, so its
  /// contrast is the system's. Its grey headers, footers and subtitles and its glass Done button
  /// report as failing or nearly passing, differently on each iOS version.
  private func audit(_ app: XCUIApplication, systemColours: Bool = false) throws {
    try app.performAccessibilityAudit { issue in
      if systemColours, issue.auditType == .contrast { return true }
      guard let element = issue.element else { return false }
      // Read now, over every bar: a sheet has its own, and it may still be moving at the start.
      return element.elementType == .button
        && app.navigationBars.allElementsBoundByIndex.contains {
          $0.frame.contains(element.frame)
        }
    }
  }

  /// The now tile's temperature, drawn once the snapshot has loaded.
  private func nowTemperature(_ app: XCUIApplication) -> XCUIElement {
    app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Temperature'")).firstMatch
  }

  /// The Overview: the stale live line (the copies are days old), the now tile and the rain tile.
  func testOverview() throws {
    for size in Self.textSizes {
      let app = launch(size: size)
      XCTAssertTrue(nowTemperature(app).waitForExistence(timeout: 10))
      try audit(app)
    }
  }

  /// The Overview offline, on the snapshot the fixtures launch saved.
  func testOffline() throws {
    for size in Self.textSizes {
      launch(size: size).terminate()
      let app = launch(["-LookoutOffline"], size: size, fixtures: false)
      XCTAssertTrue(
        app.staticTexts.matching(NSPredicate(format: "label CONTAINS 'Offline.'")).firstMatch
          .waitForExistence(timeout: 10))
      try audit(app)
    }
  }

  /// The Overview when a refresh fails with a server error, on the snapshot the fixtures launch
  /// saved.
  func testCouldNotRefresh() throws {
    for size in Self.textSizes {
      launch(size: size).terminate()
      let app = launch(["-LookoutServerError"], size: size, fixtures: false)
      // The saved snapshot's age shows as for stale, and the note says it could not refresh.
      for words in ["Stale", "Could not refresh"] {
        let label = NSPredicate(format: "label CONTAINS %@", words)
        XCTAssertTrue(app.staticTexts.matching(label).firstMatch.waitForExistence(timeout: 10))
      }
      try audit(app)
    }
  }

  func testTemperatureZoom() throws {
    for size in Self.textSizes {
      let app = launch(["-LookoutTemperatureZoom", "YES"], size: size)
      XCTAssertTrue(app.navigationBars["Temperature"].waitForExistence(timeout: 10))
      try audit(app)
    }
  }

  /// Settings: the top of the list as it opens, then its end, where the version row is.
  func testSettings() throws {
    for size in Self.textSizes {
      let app = launch(["-LookoutSettings", "YES"], size: size)
      XCTAssertTrue(app.navigationBars["Settings"].waitForExistence(timeout: 10))
      try audit(app, systemColours: true)
      let version = app.descendants(matching: .any)
        .matching(NSPredicate(format: "label MATCHES 'Version .+, build .+'")).firstMatch
      scrollToEnd(app, reaching: version)
      XCTAssertTrue(version.isHittable, "No version row at \(size)")
      try audit(app, systemColours: true)
    }
  }

  /// Scrolls until the element can be tapped, then once more, so the end of the list is at rest on
  /// screen. A list builds a row only when it is near the screen, so the element may not exist yet.
  private func scrollToEnd(_ app: XCUIApplication, reaching element: XCUIElement) {
    for _ in 0..<8 where !(element.exists && element.isHittable) { app.swipeUp() }
    app.swipeUp()
  }
}
