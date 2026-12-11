import Foundation

// Station time: snapshot timestamps as dates, and times in the station's time zone. The one
// rule for a zone the device does not know: every time shows as missing, never in a guessed zone.

extension TimeZone {
  /// A station's time zone, from the snapshot's `station.tz`; nil when the device does not know
  /// it. Pass the nil on: each `Format` time below then shows as missing.
  static func station(_ identifier: String) -> TimeZone? {
    TimeZone(identifier: identifier)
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

extension Format {
  /// A time in the station's time zone, said against the snapshot's build: `7:55 pm` on the
  /// build's station-local day, `Nov 17, 8:55 am` on any other. Missing stays `missing`.
  static func stationTime(_ ms: Int64?, in timeZone: TimeZone?, builtAtMs: Int64) -> String {
    guard let ms, let timeZone else { return missing }
    let date = Date(snapshotMs: ms)
    let sameDay = Calendar.station(timeZone).isDate(
      date, inSameDayAs: Date(snapshotMs: builtAtMs))
    return time(date, in: timeZone, format: sameDay ? "h:mm a" : "MMM d, h:mm a")
  }

  /// A clock time in the station's time zone: `4:25 pm`.
  static func clock(_ date: Date, in timeZone: TimeZone?) -> String {
    time(date, in: timeZone, format: "h:mm a")
  }

  /// When a reading was taken, in the station's time zone: `Thu, Dec 11, 3:05 pm`.
  static func stamp(_ ms: Int64, in timeZone: TimeZone?) -> String {
    time(Date(snapshotMs: ms), in: timeZone, format: "EEE, MMM d, h:mm a")
  }

  /// A time as VoiceOver says it: the time, or `missing` for the screen's dash.
  static func spokenTime(_ shown: String) -> String {
    shown == missing ? spokenMissing : shown
  }

  private static func time(_ date: Date, in timeZone: TimeZone?, format: String) -> String {
    guard let timeZone else { return missing }
    let formatter = DateFormatter()
    formatter.locale = Locale(identifier: "en_US_POSIX")
    formatter.timeZone = timeZone
    formatter.amSymbol = "am"
    formatter.pmSymbol = "pm"
    formatter.dateFormat = format
    return formatter.string(from: date)
  }
}
