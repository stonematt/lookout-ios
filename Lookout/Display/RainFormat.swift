import Foundation

extension Format {
  /// A time in the station's time zone, said against the snapshot's build: `7:55 pm` on the
  /// build's station-local day, `Nov 17, 8:55 am` on any other. Missing stays `missing`.
  static func stationTime(_ ms: Int64?, in timeZone: TimeZone, builtAtMs: Int64) -> String {
    guard let ms else { return missing }
    let date = Date(snapshotMs: ms)
    let sameDay = Calendar.station(timeZone).isDate(
      date, inSameDayAs: Date(snapshotMs: builtAtMs))
    return time(date, in: timeZone, format: sameDay ? "h:mm a" : "MMM d, h:mm a")
  }

  /// A clock time in the station's time zone: `4:25 pm`.
  static func clock(_ date: Date, in timeZone: TimeZone) -> String {
    time(date, in: timeZone, format: "h:mm a")
  }

  private static func time(_ date: Date, in timeZone: TimeZone, format: String) -> String {
    let formatter = DateFormatter()
    formatter.locale = Locale(identifier: "en_US_POSIX")
    formatter.timeZone = timeZone
    formatter.amSymbol = "am"
    formatter.pmSymbol = "pm"
    formatter.dateFormat = format
    return formatter.string(from: date)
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
