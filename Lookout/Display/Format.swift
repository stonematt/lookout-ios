import Foundation

/// Formats snapshot values for display: units, number style, signs. It chooses no value; the
/// snapshot chose them (ADR-0002). A missing value formats as `missing`, never as zero.
enum Format {
  /// Shown in place of a value the snapshot does not have.
  static let missing = "—"

  /// A temperature rounded to whole degrees: `52°`, `−3°`.
  static func degrees(_ value: Double?) -> String {
    guard let value else { return missing }
    return signedMinus(Int(value.rounded())) + "°"
  }

  /// A rain amount in inches with two decimals: `0.25 in`.
  static func inches(_ value: Double?) -> String {
    guard let value else { return missing }
    return String(format: "%.2f in", value)
  }

  /// A station-local hour (0 to 23) in words: `midnight`, `9 am`, `noon`, `10 pm`.
  static func hour(_ hour: Int) -> String {
    switch hour {
    case 0: "midnight"
    case 12: "noon"
    case 1..<12: "\(hour) am"
    default: "\(hour - 12) pm"
    }
  }

  /// Now against the usual median for the hour, as Lookout computed it:
  /// `+12° on usual for 10 pm`, `at usual for 4 pm`.
  static func nowDelta(_ delta: UsualNow?) -> String? {
    guard let delta else { return nil }
    let amount =
      delta.deltaF == 0
      ? "at usual"
      : (delta.deltaF > 0 ? "+" : "−") + "\(abs(delta.deltaF))° on usual"
    return "\(amount) for \(hour(delta.hour))"
  }

  /// A server as the server list names it: its address without `https://`,
  /// `lookout.stonecover.com`, `example.org:8443/lookout`.
  static func server(_ url: URL) -> String {
    (url.host() ?? url.absoluteString) + (url.port.map { ":\($0)" } ?? "") + url.path()
  }

  /// A count of stations: `1 station`, `4 stations`.
  static func stations(_ count: Int) -> String {
    count == 1 ? "1 station" : "\(count) stations"
  }

  /// An integer with a typographic minus sign.
  private static func signedMinus(_ value: Int) -> String {
    value < 0 ? "−\(abs(value))" : "\(value)"
  }
}
