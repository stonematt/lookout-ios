#if DEBUG
  import UIKit

  /// Opens the station menu at launch in a DEBUG build, with `-LookoutStationMenu YES`, so the
  /// simulator reaches it without a tap (CONTRIBUTING, "Setup").
  ///
  /// SwiftUI has no call that opens a `Menu`, and neither has UIKit in public, so this finds the
  /// menu's UIKit control (the one control in the window that shows a menu as its primary action)
  /// and asks its context menu interaction to present, through UIKit's private
  /// `_presentMenuAtLocation:`. DEBUG only: a private selector never ships in a release build.
  @MainActor
  enum StationMenuAtLaunch {
    static func openIfAsked() {
      guard UserDefaults.standard.bool(forKey: "LookoutStationMenu") else { return }
      Task {
        // UIKit ignores the request until the launch has settled, which in the simulator takes a
        // few seconds, so it asks every half second, for up to 15 seconds, until a menu shows.
        // Screenshot it 10 seconds after launch.
        for _ in 0..<30 {
          try? await Task.sleep(for: .milliseconds(500))
          if isMenuShown() { return }
          present()
        }
      }
    }

    /// True once a context menu's view (the presented menu) is in a window.
    private static func isMenuShown() -> Bool {
      windows.contains(where: containsMenu)
    }

    private static func containsMenu(_ view: UIView) -> Bool {
      String(describing: type(of: view)).contains("ContextMenu")
        || view.subviews.contains(where: containsMenu)
    }

    private static var windows: [UIWindow] {
      UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.flatMap(\.windows)
    }

    private static func menuControlOnScreen() -> UIControl? {
      windows.lazy.compactMap(menuControl(in:)).first
    }

    /// Presents the station menu, if its control is on screen.
    private static func present() {
      let selector = NSSelectorFromString("_presentMenuAtLocation:")
      guard let control = menuControlOnScreen(),
        let interaction = control.contextMenuInteraction, interaction.responds(to: selector),
        let method = class_getInstanceMethod(type(of: interaction), selector)
      else { return }
      typealias Present = @convention(c) (AnyObject, Selector, CGPoint) -> Void
      let present = unsafeBitCast(method_getImplementation(method), to: Present.self)
      present(interaction, selector, CGPoint(x: control.bounds.midX, y: control.bounds.midY))
    }

    private static func menuControl(in view: UIView) -> UIControl? {
      if let control = view as? UIControl, control.showsMenuAsPrimaryAction { return control }
      return view.subviews.lazy.compactMap(menuControl(in:)).first
    }
  }
#endif
