import Foundation

extension Format {
  /// A time in the station's own time zone, said against the snapshot's build: `7:55 pm` on the
  /// build's station-local day, `Nov 17, 8:55 am` on any other. Missing stays `missing`.
  static func stationTime(_ ms: Int64?, timeZone identifier: String, builtAtMs: Int64) -> String {
    guard let ms, let timeZone = TimeZone(identifier: identifier) else { return missing }
    let date = Date(snapshotMs: ms)
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = timeZone
    let sameDay = calendar.isDate(date, inSameDayAs: Date(snapshotMs: builtAtMs))
    let formatter = DateFormatter()
    formatter.locale = Locale(identifier: "en_US_POSIX")
    formatter.timeZone = timeZone
    formatter.amSymbol = "am"
    formatter.pmSymbol = "pm"
    formatter.dateFormat = sameDay ? "h:mm a" : "MMM d, h:mm a"
    return formatter.string(from: date)
  }
}

extension Date {
  /// A date from a snapshot timestamp in milliseconds since 1970.
  init(snapshotMs milliseconds: Int64) {
    self.init(timeIntervalSince1970: TimeInterval(milliseconds) / 1000)
  }
}
