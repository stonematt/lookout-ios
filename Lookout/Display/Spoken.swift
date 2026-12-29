import Foundation

/// What VoiceOver says for a number: its unit in words. The screen's `52°`, `0.25 in` and `5 m`
/// read aloud as a bare number, the word "in" or the letter "m", so each view that draws one gives
/// VoiceOver these words as its label. Like `Format`, it words values and chooses none.
extension Format {
  /// Said in place of a value the snapshot does not have; the screen's `—` reads as "em dash".
  static let spokenMissing = "missing"

  /// A temperature in whole degrees: `52 degrees`, `minus 3 degrees`, `1 degree`.
  static func spokenDegrees(_ value: Double?) -> String {
    guard let value, value.isFinite else { return spokenMissing }
    let whole = Int(value.rounded())
    return (whole < 0 ? "minus " : "") + plural(abs(whole), "degree")
  }

  /// A rain amount in inches with two decimals: `0.25 inches`.
  static func spokenInches(_ value: Double?) -> String {
    guard let value, value.isFinite else { return spokenMissing }
    return String(format: "%.2f inches", value)
  }

  /// Now against the usual median for the hour: `12 degrees above usual for 10 pm`.
  static func spokenNowDelta(_ delta: UsualNow?) -> String? {
    guard let delta else { return nil }
    let amount =
      delta.deltaF == 0
      ? "at usual"
      : plural(abs(delta.deltaF), "degree") + (delta.deltaF > 0 ? " above usual" : " below usual")
    return "\(amount) for \(hour(delta.hour))"
  }

  /// A time as VoiceOver says it: the time, or `missing` for the screen's dash.
  static func spokenTime(_ shown: String) -> String {
    shown == missing ? spokenMissing : shown
  }

  /// `1 hour`, `5 hours`.
  static func plural(_ count: Int, _ unit: String) -> String {
    "\(count) \(unit)\(count == 1 ? "" : "s")"
  }
}

extension DataAge {
  /// The live line's words as VoiceOver says them: `5 minutes ago`, `Stale: 1 day 14 hours old`.
  var spokenText: String {
    guard let ageMs else { return text }
    let duration = Self.spokenDuration(ageMs)
    return isStale ? "Stale: \(duration) old" : "\(duration) ago"
  }

  /// A duration as `duration(_:)` writes it, in words: `under 1 minute`, `1 hour 5 minutes`,
  /// `1 day` (a zero part is left unsaid).
  static func spokenDuration(_ ms: Int64) -> String {
    let minutes = Int(max(0, ms) / 60_000)
    if minutes < 1 { return "under 1 minute" }
    if minutes < 60 { return Format.plural(minutes, "minute") }
    let hours = minutes / 60
    if hours < 24 {
      return minutes % 60 == 0
        ? Format.plural(hours, "hour")
        : "\(Format.plural(hours, "hour")) \(Format.plural(minutes % 60, "minute"))"
    }
    let days = Format.plural(hours / 24, "day")
    return hours % 24 == 0 ? days : "\(days) \(Format.plural(hours % 24, "hour"))"
  }
}

extension AppVersion {
  /// The version row as VoiceOver says it, whole: `Version 0.1.0, build 1`.
  var spokenText: String {
    "Version \(version ?? Format.spokenMissing), build \(build ?? Format.spokenMissing)"
  }
}
