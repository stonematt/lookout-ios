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

  /// How long to wait for a screen, in seconds. A CI runner can stall for tens of seconds; a wait
  /// ends as soon as its condition holds, so a fast simulator never waits this long.
  private static let longestWait: TimeInterval = 60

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
  ///
  /// Every other issue fails the test in words that name the element, the kind of issue and the
  /// text size, which the audit's own failure ("Contrast failed") does not.
  private func audit(_ app: XCUIApplication, size: String, systemColours: Bool = false) {
    waitUntilSettled(app, size: size)
    do {
      try app.performAccessibilityAudit { issue in
        if systemColours, issue.auditType == .contrast { return true }
        // Read now, not before the audit: a sheet may still be moving when the audit starts.
        if let element = issue.element, element.elementType == .button,
          app.navigationBars.buttons.allElementsBoundByIndex.contains(where: {
            $0.frame == element.frame
          })
        {
          return true
        }
        let element = issue.element.map { "\($0)" } ?? "no element"
        XCTFail("\(issue.compactDescription): \(element), at \(size). \(issue.detailedDescription)")
        // Handled: the line above is its failure.
        return true
      }
    } catch {
      XCTFail("The audit did not finish, at \(size): \(error.localizedDescription)")
    }
  }

  /// Waits until the screen has stopped changing: two screenshots a second apart, with an answer
  /// from the app between them, are the same. The audit measures contrast on a screenshot, and on
  /// a slow simulator the app reports its elements before the screen shows them fully drawn.
  private func waitUntilSettled(_ app: XCUIApplication, size: String) {
    let deadline = Date(timeIntervalSinceNow: Self.longestWait)
    var last = XCUIScreen.main.screenshot().pngRepresentation
    while Date() < deadline {
      Thread.sleep(forTimeInterval: 1)
      _ = app.frame
      let next = XCUIScreen.main.screenshot().pngRepresentation
      if next == last { return }
      last = next
    }
    XCTFail("The screen was still changing after \(Self.longestWait) seconds, at \(size)")
  }

  /// The now tile's temperature, drawn once the snapshot has loaded.
  private func nowTemperature(_ app: XCUIApplication) -> XCUIElement {
    app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Temperature'")).firstMatch
  }

  /// The Overview: the stale live line (the copies are days old), the now tile and the rain tile.
  func testOverview() {
    for size in Self.textSizes {
      let app = launch(size: size)
      XCTAssertTrue(nowTemperature(app).waitForExistence(timeout: Self.longestWait))
      audit(app, size: size)
    }
  }

  /// The Overview offline, on the snapshot the fixtures launch saved.
  func testOffline() {
    for size in Self.textSizes {
      launch(size: size).terminate()
      let app = launch(["-LookoutOffline"], size: size, fixtures: false)
      XCTAssertTrue(
        app.staticTexts.matching(NSPredicate(format: "label CONTAINS 'Offline.'")).firstMatch
          .waitForExistence(timeout: Self.longestWait))
      audit(app, size: size)
    }
  }

  /// The Overview when a refresh fails with a server error, on the snapshot the fixtures launch
  /// saved.
  func testCouldNotRefresh() {
    for size in Self.textSizes {
      launch(size: size).terminate()
      let app = launch(["-LookoutServerError"], size: size, fixtures: false)
      // The saved snapshot's age shows as for stale, and the note says it could not refresh.
      for words in ["Stale", "Could not refresh"] {
        let label = NSPredicate(format: "label CONTAINS %@", words)
        XCTAssertTrue(
          app.staticTexts.matching(label).firstMatch.waitForExistence(timeout: Self.longestWait))
      }
      audit(app, size: size)
    }
  }

  /// Temporary, for #37: does this runner's Xcode give the audit the test's time allowance? The
  /// app stops for 20 seconds in the middle of an audit, past the 15 second default.
  func testAuditOutlastsAStall() throws {
    let app = launch(size: Self.textSizes[0])
    XCTAssertTrue(nowTemperature(app).waitForExistence(timeout: Self.longestWait))
    let pid = try XCTUnwrap(
      app.debugDescription.firstMatch(of: /pid: (\d+)/).flatMap { pid_t($0.1) })
    waitUntilSettled(app, size: Self.textSizes[0])
    DispatchQueue.global().asyncAfter(deadline: .now() + 0.3) { kill(pid, SIGSTOP) }
    DispatchQueue.global().asyncAfter(deadline: .now() + 20.3) { kill(pid, SIGCONT) }
    let start = Date()
    defer { print("STALL-37 the audit took \(Date().timeIntervalSince(start)) s") }
    try app.performAccessibilityAudit()
  }

  func testTemperatureZoom() {
    for size in Self.textSizes {
      let app = launch(["-LookoutTemperatureZoom", "YES"], size: size)
      XCTAssertTrue(app.navigationBars["Temperature"].waitForExistence(timeout: Self.longestWait))
      audit(app, size: size)
    }
  }

  /// Settings: the top of the list as it opens, then its end, where the version row is.
  func testSettings() {
    for size in Self.textSizes {
      let app = launch(["-LookoutSettings", "YES"], size: size)
      XCTAssertTrue(app.navigationBars["Settings"].waitForExistence(timeout: Self.longestWait))
      audit(app, size: size, systemColours: true)
      let version = app.descendants(matching: .any)
        .matching(NSPredicate(format: "label MATCHES 'Version .+, build .+'")).firstMatch
      scrollToEnd(app, reaching: version)
      XCTAssertTrue(version.isHittable, "No version row at \(size)")
      audit(app, size: size, systemColours: true)
    }
  }

  /// Scrolls until the element can be tapped, then once more, so the end of the list is at rest on
  /// screen. A list builds a row only when it is near the screen, so the element may not exist yet.
  private func scrollToEnd(_ app: XCUIApplication, reaching element: XCUIElement) {
    for _ in 0..<8 where !(element.exists && element.isHittable) { app.swipeUp() }
    app.swipeUp()
  }
}
