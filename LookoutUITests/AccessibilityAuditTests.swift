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
  private static let longestWait: TimeInterval = 120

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
    // Contrast goes first, alone. The Dynamic Type checks step the app through every text size
    // and back while they run, and contrast is measured on a screenshot: in one audit, a stall can
    // set a text's frame at one size against pixels drawn at another. Together the two cover all.
    for types in [.contrast, XCUIAccessibilityAuditType.all.subtracting(.contrast)] {
      waitUntilSettled(app, size: size)
      do {
        try app.performAccessibilityAudit(for: types) { issue in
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
          XCTFail(
            "\(issue.compactDescription): \(element), at \(size). \(issue.detailedDescription)")
          // Handled: the line above is its failure.
          return true
        }
      } catch {
        XCTFail("The audit did not finish, at \(size): \(error.localizedDescription)")
      }
    }
  }

  /// Waits until the screen has stopped changing: two screenshots, with an answer from the app
  /// and then a second to draw between them, are the same. The app can report its elements
  /// before the screen shows them fully drawn.
  private func waitUntilSettled(_ app: XCUIApplication, size: String) {
    let deadline = Date(timeIntervalSinceNow: Self.longestWait)
    var last = XCUIScreen.main.screenshot().pngRepresentation
    while Date() < deadline {
      // The app answers first, so a stalled app cannot spend the second meant for drawing.
      let answered = (try? app.snapshot()) != nil
      Thread.sleep(forTimeInterval: 1)
      let next = XCUIScreen.main.screenshot().pngRepresentation
      if answered, next == last { return }
      last = next
    }
    XCTFail(
      "The screen was still changing, or the app did not answer, for \(Self.longestWait) seconds, "
        + "at \(size)")
  }

  /// Waits until the app shows an element that matches. It reads `snapshot()`, not
  /// `waitForExistence`: while the app is stalled a snapshot throws, which is a "not yet", but an
  /// element query fails the test after about 30 seconds.
  private func waitFor(
    _ name: String, in app: XCUIApplication, size: String,
    where matches: (any XCUIElementSnapshot) -> Bool
  ) {
    func isShown(in snapshot: any XCUIElementSnapshot) -> Bool {
      matches(snapshot) || snapshot.children.contains(where: isShown)
    }
    let deadline = Date(timeIntervalSinceNow: Self.longestWait)
    while Date() < deadline {
      if let snapshot = try? app.snapshot(), isShown(in: snapshot) { return }
      Thread.sleep(forTimeInterval: 0.5)
    }
    XCTFail("The app did not show \(name) in \(Self.longestWait) seconds, at \(size)")
  }

  /// The Overview: the stale live line (the copies are days old), the now tile and the rain tile.
  func testOverview() {
    for size in Self.textSizes {
      let app = launch(size: size)
      // The now tile's temperature, drawn once the snapshot has loaded.
      waitFor("the temperature", in: app, size: size) {
        $0.elementType == .button && $0.label.hasPrefix("Temperature")
      }
      audit(app, size: size)
    }
  }

  /// The Overview offline, on the snapshot the fixtures launch saved.
  func testOffline() {
    for size in Self.textSizes {
      launch(size: size).terminate()
      let app = launch(["-LookoutOffline"], size: size, fixtures: false)
      waitFor("the offline note", in: app, size: size) {
        $0.elementType == .staticText && $0.label.contains("Offline.")
      }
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
        waitFor("\"\(words)\"", in: app, size: size) {
          $0.elementType == .staticText && $0.label.contains(words)
        }
      }
      audit(app, size: size)
    }
  }

  /// Temporary, for #37: on this runner, does a stall during an audit give a false contrast issue
  /// when every type is audited together, and when contrast is audited alone?
  func testAContrastUnderStalls() throws {
    let size = Self.textSizes[0]
    for round in 1...4 {
      for (name, types) in [("all", XCUIAccessibilityAuditType.all), ("contrast", .contrast)] {
        let app = launch(size: size)
        waitUntilSettled(app, size: size)
        let pid = try XCTUnwrap(
          app.debugDescription.firstMatch(of: /pid: (\d+)/).flatMap { pid_t($0.1) })
        DispatchQueue.global().asyncAfter(deadline: .now() + 0.3) { kill(pid, SIGSTOP) }
        DispatchQueue.global().asyncAfter(deadline: .now() + 8.3) { kill(pid, SIGCONT) }
        var found: [String] = []
        let start = Date()
        try app.performAccessibilityAudit(for: types) { issue in
          found.append("\(issue.compactDescription) \(issue.element.map { "\($0)" } ?? "-")")
          return true
        }
        let took = Date().timeIntervalSince(start)
        print("STALL-37 round \(round) \(name) took \(took) s: \(found)")
        Thread.sleep(forTimeInterval: max(0, 9 - took))
      }
    }
  }

  func testTemperatureZoom() {
    for size in Self.textSizes {
      let app = launch(["-LookoutTemperatureZoom", "YES"], size: size)
      waitFor("the temperature zoom", in: app, size: size) {
        $0.elementType == .navigationBar && $0.identifier == "Temperature"
      }
      audit(app, size: size)
    }
  }

  /// Settings: the top of the list as it opens, then its end, where the version row is.
  func testSettings() {
    for size in Self.textSizes {
      let app = launch(["-LookoutSettings", "YES"], size: size)
      waitFor("Settings", in: app, size: size) {
        $0.elementType == .navigationBar && $0.identifier == "Settings"
      }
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
