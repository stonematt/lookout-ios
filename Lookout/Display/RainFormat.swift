import Foundation

extension Format {
  /// A time in the station's time zone, said against the snapshot's build: `7:55 pm` on the
  /// build's station-local day, `Nov 17, 8:55 am` on any other. Missing stays `missing`.
  static func stationTime(_ ms: Int64?, in timeZone: TimeZone, builtAtMs: Int64) -> String {
    guard let ms else { return missing }
    let date = Date(snapshotMs: ms)
    let sameDay = Calendar.station(timeZone).isDate(
      date, inSameDayAs: Date(snapshotMs: builtAtMs))
    let formatter = DateFormatter()
    formatter.locale = Locale(identifier: "en_US_POSIX")
    formatter.timeZone = timeZone
    formatter.amSymbol = "am"
    formatter.pmSymbol = "pm"
    formatter.dateFormat = sameDay ? "h:mm a" : "MMM d, h:mm a"
    return formatter.string(from: date)
  }

  /// A rain amount's number alone, in the style of `inches`, for a chart axis: `0.20`.
  static func inchesNumber(_ value: Double) -> String {
    String(format: "%.2f", value)
  }
}

extension Calendar {
  /// The Gregorian calendar in a station's time zone.
  static func station(_ timeZone: TimeZone) -> Calendar {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = timeZone
    return calendar
  }
}

extension Date {
  /// A date from a snapshot timestamp in milliseconds since 1970.
  init(snapshotMs milliseconds: Int64) {
    self.init(timeIntervalSince1970: TimeInterval(milliseconds) / 1000)
  }
}
