import XCTest

/// Xcode's accessibility audit over each screen of the first release, drawn from the snapshot
/// copies (the DEBUG launch arguments in CONTRIBUTING), so it never reads the network. The newest
/// reading in them is given a fixed age, so what the audit sees does not depend on the date.
@MainActor
final class AccessibilityAuditTests: XCTestCase {
  /// The live snapshot copies, read by the simulator from this checkout.
  private static let fixtures = URL(filePath: #filePath)
    .deletingLastPathComponent().deletingLastPathComponent()
    .appending(path: "LookoutTests/Fixtures/live")

  /// The age of the newest reading at each launch: 1 d 9 h, and half an hour more, so the words
  /// cannot change during a test. Not every age passes: the audit reports "Text clipped" on the
  /// stale chip at "19 d 10 h". https://github.com/stonematt/lookout-ios/issues/47 asks whether
  /// that clipping is real.
  private static let readingAge: TimeInterval = (33 * 60 + 30) * 60

  /// `readingAge` in the words the stale chip shows. A UI test reads the chip's own text, not the
  /// live line's VoiceOver label ("1 day 9 hours").
  private static let staleWords = "Stale: 1 d 9 h old"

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

  /// Copies the live snapshot copies to a directory of this test's own, with the newest reading
  /// `readingAge` before now. Nothing else in them changes, and the test deletes it when it ends.
  private func fixturesAtFixedAge() throws -> URL {
    let files = FileManager.default
    let copy = files.temporaryDirectory.appending(path: "Fixtures-\(UUID().uuidString)")
    addTeardownBlock { try? FileManager.default.removeItem(at: copy) }
    try files.copyItem(at: Self.fixtures, to: copy)
    let observedAtMs = Int64(
      Date(timeIntervalSinceNow: -Self.readingAge).timeIntervalSince1970 * 1000)
    for name in ["dashboard.json", "dashboard-salmon-run.json"] {
      let file = copy.appending(path: name)
      var document = try XCTUnwrap(
        JSONSerialization.jsonObject(with: Data(contentsOf: file)) as? [String: Any])
      document["observed_at_ms"] = observedAtMs
      try JSONSerialization.data(withJSONObject: document).write(to: file)
    }
    return copy
  }

  private func launch(
    _ arguments: [String] = [], size: String, fixtures: Bool = true
  ) throws -> XCUIApplication {
    let app = XCUIApplication()
    app.launchArguments =
      (fixtures ? ["-LookoutFixtures", try fixturesAtFixedAge().path(percentEncoded: false)] : [])
      + arguments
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

  /// Waits until the app's elements have stopped changing and no system notification banner is up.
  /// The app reports the same elements in the same places twice, a second apart, then has a second
  /// to draw them. The audit measures contrast on a screenshot, and the app can report its elements
  /// before the screen shows them fully drawn. A banner, such as a new simulator's "Ready for Apple
  /// Intelligence", covers part of the app and shades the text below it. Nothing else that could
  /// cover the app, such as a system alert, is checked.
  ///
  /// It compares elements, not screenshots. On a stalled simulator `snapshot()` throws, which is a
  /// "not yet". A screenshot that times out ends the test there and restarts the runner; inside
  /// `XCTExpectFailure` the test even passes, without its audit (#49).
  private func waitUntilSettled(_ app: XCUIApplication, size: String) {
    let system = XCUIApplication(bundleIdentifier: "com.apple.springboard")
    let deadline = Date(timeIntervalSinceNow: Self.longestWait)
    var last: NSDictionary?
    var blocker = "the app did not answer"
    while Date() < deadline {
      let elements = (try? app.snapshot()).map { $0.dictionaryRepresentation as NSDictionary }
      let systemScreen = try? system.snapshot()
      Thread.sleep(forTimeInterval: 1)
      if elements == nil {
        blocker = "the app did not answer"
      } else if let systemScreen {
        if let notification = Self.notification(in: systemScreen) {
          blocker = "a system notification banner was up: \"\(notification)\""
        } else if elements == last {
          return
        } else if last == nil {
          blocker = "the app had only just answered"
        } else {
          blocker = "the app's elements were still changing"
        }
      } else {
        blocker = "the system did not say whether a notification banner was up"
      }
      last = elements
    }
    XCTFail("The app was not ready to audit in \(Self.longestWait) seconds, at \(size): \(blocker)")
  }

  /// The words of the system notification on screen, if one is up.
  private static func notification(in snapshot: any XCUIElementSnapshot) -> String? {
    if snapshot.identifier == "NotificationShortLookView" { return snapshot.label }
    return snapshot.children.lazy.compactMap(notification(in:)).first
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

  /// Waits until the stale chip shows the fixed age. A chip that follows the clock again ends the
  /// test here, in words that say so: the audit of another age would answer for the date.
  private func waitForFixedAge(in app: XCUIApplication, size: String) {
    continueAfterFailure = false
    waitFor("the fixed age \"\(Self.staleWords)\" on the stale chip", in: app, size: size) {
      $0.elementType == .staticText && $0.label.contains(Self.staleWords)
    }
    continueAfterFailure = true
  }

  /// Launches on the snapshot copies until the snapshot is on screen, which is after the app saved
  /// it, then quits. The next launch without them shows the saved snapshot.
  private func saveSnapshot(size: String) throws {
    let app = try launch(size: size)
    waitForFixedAge(in: app, size: size)
    app.terminate()
  }

  /// The Overview: the stale live line (at the fixed age), the now tile and the rain tile.
  func testOverview() throws {
    for size in Self.textSizes {
      let app = try launch(size: size)
      // The now tile's temperature, drawn once the snapshot has loaded.
      waitFor("the temperature", in: app, size: size) {
        $0.elementType == .button && $0.label.hasPrefix("Temperature")
      }
      waitForFixedAge(in: app, size: size)
      audit(app, size: size)
    }
  }

  /// The Overview offline, on the snapshot the fixtures launch saved.
  func testOffline() throws {
    for size in Self.textSizes {
      try saveSnapshot(size: size)
      let app = try launch(["-LookoutOffline"], size: size, fixtures: false)
      waitFor("the offline note", in: app, size: size) {
        $0.elementType == .staticText && $0.label.contains("Offline.")
      }
      waitForFixedAge(in: app, size: size)
      audit(app, size: size)
    }
  }

  /// The Overview when a refresh fails with a server error, on the snapshot the fixtures launch
  /// saved.
  func testCouldNotRefresh() throws {
    for size in Self.textSizes {
      try saveSnapshot(size: size)
      let app = try launch(["-LookoutServerError"], size: size, fixtures: false)
      // The saved snapshot's age shows as for stale, and the note says it could not refresh.
      waitFor("the could-not-refresh note", in: app, size: size) {
        $0.elementType == .staticText && $0.label.contains("Could not refresh")
      }
      waitForFixedAge(in: app, size: size)
      audit(app, size: size)
    }
  }

  func testTemperatureZoom() throws {
    for size in Self.textSizes {
      let app = try launch(["-LookoutTemperatureZoom", "YES"], size: size)
      waitFor("the temperature zoom", in: app, size: size) {
        $0.elementType == .navigationBar && $0.identifier == "Temperature"
      }
      audit(app, size: size)
    }
  }

  /// Settings: the top of the list as it opens, then its end, where the privacy policy link and the
  /// version row are.
  func testSettings() throws {
    for size in Self.textSizes {
      let app = try launch(["-LookoutSettings", "YES"], size: size)
      waitFor("Settings", in: app, size: size) {
        $0.elementType == .navigationBar && $0.identifier == "Settings"
      }
      audit(app, size: size, systemColours: true)
      let version = app.descendants(matching: .any)
        .matching(NSPredicate(format: "label MATCHES 'Version .+, build .+'")).firstMatch
      scrollToEnd(app, reaching: version)
      XCTAssertTrue(version.isHittable, "No version row at \(size)")
      // By type: VoiceOver says "Link" for it, which it does not for a button.
      XCTAssertTrue(
        app.links["Privacy policy"].isHittable, "No privacy policy link at \(size)")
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
