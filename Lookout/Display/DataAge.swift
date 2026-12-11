import Foundation

/// How old the newest reading is, as the Overview's live line says it: `5 m ago`, or past the
/// stale limit `Stale: 1 h 5 m old`. It counts from the snapshot's `observed_at_ms` on the phone's
/// clock, so it keeps counting while a saved or old snapshot stays on screen. The words are the
/// web's (`dataAge()` in Lookout's `web/src/format.ts`).
struct DataAge: Equatable, Sendable {
  // TEMPORARY until stonematt/lookout#802 publishes the stale limit in the snapshot. This is the
  // web's limit (`STALE_AFTER_MS` in Lookout's `web/src/format.ts`), copied as a sanctioned
  // stopgap; it is the one place the app keeps it. Replace it with the snapshot's value.
  static let staleAfterMs: Int64 = 15 * 60_000

  /// Milliseconds since the newest reading, or nil when the station has none.
  let ageMs: Int64?
  /// True past the stale limit, or with no reading at all.
  let isStale: Bool
  /// The words the live line shows.
  let text: String

  /// The age of a reading taken at `observedAtMs`, at `now`.
  init(observedAtMs: Int64?, now: Date) {
    guard let observedAtMs else {
      self.init(ageMs: nil, isStale: true, text: "No reading yet")
      return
    }
    let ageMs = max(0, Int64((now.timeIntervalSince1970 * 1000).rounded()) - observedAtMs)
    let isStale = ageMs > Self.staleAfterMs
    let duration = Self.duration(ageMs)
    self.init(
      ageMs: ageMs, isStale: isStale, text: isStale ? "Stale: \(duration) old" : "\(duration) ago")
  }

  private init(ageMs: Int64?, isStale: Bool, text: String) {
    self.ageMs = ageMs
    self.isStale = isStale
    self.text = text
  }

  /// A duration as the web's `formatDuration` writes it: `under 1 m`, `41 m`, `1 h 5 m`, `2 d 3 h`.
  static func duration(_ ms: Int64) -> String {
    let minutes = max(0, ms) / 60_000
    if minutes < 1 { return "under 1 m" }
    if minutes < 60 { return "\(minutes) m" }
    let hours = minutes / 60
    if hours < 24 { return minutes % 60 == 0 ? "\(hours) h" : "\(hours) h \(minutes % 60) m" }
    return "\(hours / 24) d \(hours % 24) h"
  }

  /// When a reading was taken, in the station's time zone: `Thu, Dec 11, 3:05 pm`.
  static func stamp(_ observedAtMs: Int64, timeZone: TimeZone) -> String {
    let formatter = DateFormatter()
    formatter.locale = Locale(identifier: "en_US_POSIX")
    formatter.timeZone = timeZone
    formatter.dateFormat = "EEE, MMM d, h:mm a"
    formatter.amSymbol = "am"
    formatter.pmSymbol = "pm"
    return formatter.string(from: Date(timeIntervalSince1970: Double(observedAtMs) / 1000))
  }
}
