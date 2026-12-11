import SwiftUI

/// Lexend, bundled from its OFL source (see `Resources/Fonts/OFL.txt`). Lexend carries numbers and
/// findings; SF Pro (the system font) carries system chrome.
enum Lexend {
  /// The family name the bundled variable font registers under.
  static let family = "Lexend"

  /// A Lexend font for a type token, scaled with Dynamic Type relative to `textStyle`.
  static func font(_ token: TypeToken, relativeTo textStyle: Font.TextStyle = .body) -> Font {
    let style = Tokens.bundled.type(token)
    return Font.custom(family, size: style.size, relativeTo: textStyle)
      .weight(weight(style.weight))
      .monospacedDigit()
  }

  /// Maps a CSS font weight to the nearest SwiftUI weight.
  static func weight(_ css: Int) -> Font.Weight {
    switch css {
    case ..<150: .ultraLight
    case ..<250: .thin
    case ..<350: .light
    case ..<450: .regular
    case ..<550: .medium
    case ..<650: .semibold
    case ..<750: .bold
    case ..<850: .heavy
    default: .black
    }
  }
}

extension View {
  /// Sets Lexend in a type token, with the token's tracking.
  func lexend(_ token: TypeToken, relativeTo textStyle: Font.TextStyle = .body) -> some View {
    let style = Tokens.bundled.type(token)
    return self.font(Lexend.font(token, relativeTo: textStyle))
      .tracking(style.tracking * style.size)
  }
}
