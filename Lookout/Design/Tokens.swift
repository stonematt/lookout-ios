import SwiftUI
import UIKit

/// Lookout's design tokens, read from the bundled copy of Lookout's `design-system/tokens.json`
/// (ADR-0003). The values live only in that file; Swift names the tokens it uses.
/// Refresh the copy with `scripts/refresh-snapshot-copies.sh`.
struct Tokens: Sendable {
  /// A colour token's two theme values, as hex strings.
  struct ThemeValue: Decodable, Sendable, Equatable {
    let dark: String
    let light: String
  }

  /// A type style: size in points, weight and tracking.
  struct TypeStyle: Sendable, Equatable {
    let size: CGFloat
    let weight: Int
    /// Letter spacing in em.
    let tracking: CGFloat
  }

  let colors: [String: ThemeValue]
  let types: [String: TypeStyle]
  let lengths: [String: CGFloat]

  /// The tokens bundled with the app.
  static let bundled: Tokens = {
    guard let url = Bundle.main.url(forResource: "tokens", withExtension: "json"),
      let data = try? Data(contentsOf: url),
      let tokens = try? Tokens(json: data)
    else { preconditionFailure("tokens.json is missing from the app bundle or unreadable") }
    return tokens
  }()

  init(json data: Data) throws {
    let file = try JSONDecoder().decode(TokenFile.self, from: data)
    colors = Dictionary(
      file.color.tokens.map { ($0.name, $0.value) }, uniquingKeysWith: { first, _ in first })
    var types: [String: TypeStyle] = [:]
    for style in file.type.groups.flatMap(\.styles) {
      guard let size = Self.points(style.fontSize) else { continue }
      let tracking = style.letterSpacing.flatMap {
        Double($0.replacingOccurrences(of: "em", with: ""))
      }
      types[style.name] = TypeStyle(
        size: size, weight: style.fontWeight, tracking: CGFloat(tracking ?? 0))
    }
    self.types = types
    var lengths: [String: CGFloat] = [:]
    for token in file.spacing.tokens + file.radius.tokens + file.hatching.tokens
      + file.size.tokens
    {
      lengths[token.name] = Self.points(token.value)
    }
    self.lengths = lengths
  }

  /// Converts a CSS length (`16px`, `1.25rem`) to points. One rem is 16 points, as on the web.
  static func points(_ css: String) -> CGFloat? {
    if css.hasSuffix("rem"), let rem = Double(css.dropLast(3)) { return CGFloat(rem * 16) }
    if css.hasSuffix("px"), let px = Double(css.dropLast(2)) { return CGFloat(px) }
    return nil
  }

  func color(_ token: ColorToken) -> Color {
    guard let value = colors[token.rawValue],
      let dark = UIColor(hex: value.dark), let light = UIColor(hex: value.light)
    else { preconditionFailure("colour token \(token.rawValue) is missing from tokens.json") }
    return Color(
      uiColor: UIColor { $0.userInterfaceStyle == .dark ? dark : light })
  }

  func type(_ token: TypeToken) -> TypeStyle {
    guard let style = types[token.rawValue] else {
      preconditionFailure("type token \(token.rawValue) is missing from tokens.json")
    }
    return style
  }

  func length(_ token: LengthToken) -> CGFloat {
    guard let length = lengths[token.rawValue] else {
      preconditionFailure("length token \(token.rawValue) is missing from tokens.json")
    }
    return length
  }
}

/// The colour tokens the app uses, by their name in tokens.json.
enum ColorToken: String, CaseIterable, Sendable {
  case ground
  case tile
  case nowSurface = "now-surface"
  case ink
  case ink2 = "ink-2"
  case ink3 = "ink-3"
  case tempBand = "temp-band"
  case tempBandEdge = "temp-band-edge"
  case tempIqr = "temp-iqr"
  case median
  case ruleStrong = "rule-strong"
  case inkOnNow = "ink-on-now"
  case now
  case hatch
  case rainLine = "rain-line"
  case rainBar = "rain-bar"
  case rule
}

/// The type tokens the app uses, by their name in tokens.json.
enum TypeToken: String, CaseIterable, Sendable {
  case displayPhone = "display-phone"
  case findingPhone = "finding-phone"
  case statPhone = "stat-phone"
  case label
  case annotation
  case kicker
  case body
}

/// The spacing, radius, hatching and size tokens the app uses, by their name in tokens.json.
enum LengthToken: String, CaseIterable, Sendable {
  case s1 = "s-1"
  case s2 = "s-2"
  case s3 = "s-3"
  case s4 = "s-4"
  case gutter
  case tilePadPhone = "tile-pad-phone"
  case radiusTilePhone = "r-tile-phone"
  case hatchChipStripe = "hatch-chip-stripe"
  case hatchChipRepeat = "hatch-chip-repeat"
  case hatchSwatch = "hatch-swatch"
  case radiusCell = "r-cell"
}

private struct TokenFile: Decodable {
  struct Named<Value: Decodable>: Decodable {
    let name: String
    let value: Value
  }
  struct ColorGroup: Decodable { let tokens: [Named<Tokens.ThemeValue>] }
  struct LengthGroup: Decodable { let tokens: [Named<String>] }
  struct Style: Decodable {
    let name: String
    let fontSize: String
    let fontWeight: Int
    let letterSpacing: String?
  }
  struct TypeGroup: Decodable { let styles: [Style] }
  struct TypeFile: Decodable { let groups: [TypeGroup] }

  let color: ColorGroup
  let type: TypeFile
  let spacing: LengthGroup
  let radius: LengthGroup
  let hatching: LengthGroup
  let size: LengthGroup
}

extension UIColor {
  /// A colour from a `#rrggbb` string.
  fileprivate convenience init?(hex: String) {
    guard hex.hasPrefix("#"), hex.count == 7, let rgb = UInt32(hex.dropFirst(), radix: 16) else {
      return nil
    }
    self.init(
      red: CGFloat((rgb >> 16) & 0xFF) / 255, green: CGFloat((rgb >> 8) & 0xFF) / 255,
      blue: CGFloat(rgb & 0xFF) / 255, alpha: 1)
  }
}

extension Color {
  /// A colour from Lookout's tokens.
  static func token(_ token: ColorToken) -> Color { Tokens.bundled.color(token) }
}

extension CGFloat {
  /// A spacing, radius, hatching or size length from Lookout's tokens.
  static func token(_ token: LengthToken) -> CGFloat { Tokens.bundled.length(token) }
}
