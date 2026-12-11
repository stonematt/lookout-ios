import Foundation

/// What the temperature zoom draws, read from one snapshot: today against the usual band, the
/// windows and the whole record, and now. It places and labels the snapshot's values on the
/// charts' axes and chooses none of them (ADR-0002): every number is the snapshot's own.
struct TemperatureZoom: Equatable {
  /// One station-local hour of the usual band, at the middle of its hour.
  struct BandHour: Equatable, Identifiable {
    /// Hours since local midnight: the hour plus a half.
    let x: Double
    let q1: Double?
    let q3: Double?
    let median: Double?
    var id: Double { x }
  }

  /// One of today's ribbon slots that has a reading.
  struct DayPoint: Equatable, Identifiable {
    /// Hours since local midnight at the slot's start.
    let x: Double
    let temperature: Double
    /// Which unbroken run of readings it is in: a slot without a reading starts a new one, so a
    /// gap stays a gap in the line.
    let segment: Int
    var id: Double { x }
  }

  /// One row of the windows chart.
  struct Row: Equatable, Identifiable {
    enum Kind: Equatable {
      /// Today's usual low to usual high, from the ten-day list's last day.
      case usual
      /// A window of the temperature context, or the Full history.
      case window
    }

    let name: String
    let kind: Kind
    let low: Double?
    let q1: Double?
    let q3: Double?
    let high: Double?
    /// The window's values are prorated, shown with ≈.
    let prorated: Bool
    var id: String { name }

    /// The row as VoiceOver says it: `90 days, about 30 degrees to 83 degrees`. The screen's `≈`
    /// reads as "almost equal to", so a prorated window says "about".
    var spokenRange: String {
      guard low != nil || high != nil else { return "\(name), \(Format.spokenMissing)" }
      let range = "\(Format.spokenDegrees(low)) to \(Format.spokenDegrees(high))"
      return "\(name), \(prorated ? "about " : "")\(range)"
    }
  }

  /// The current temperature, the windows' now rule.
  let now: Double?
  /// Where now falls on today's hour axis; nil when the reading is not from the snapshot's today.
  let nowHour: Double?
  /// The usual band's 24 hours.
  let band: [BandHour]
  /// What the band is over, as the web hero labels it.
  let bandLabel: String
  /// Whether the band has a middle half, not only a median.
  let bandHasMiddleHalf: Bool
  /// Today's line.
  let today: [DayPoint]
  /// The usual range, the shown windows, then the Full history.
  let rows: [Row]
  /// Where now sits against the whole record's middle half: "above", "below" or "inside".
  let position: String?
  /// The windows chart's temperature axis: every row's low and high, and now, out to whole tens.
  var windowsDomain: ClosedRange<Double> {
    let values = rows.flatMap { [$0.low, $0.high] }.compactMap { $0 } + (now.map { [$0] } ?? [])
    guard let low = values.min(), let high = values.max() else { return 0...100 }
    let floor = (low / 10).rounded(.down) * 10
    return floor...max((high / 10).rounded(.up) * 10, floor + 10)
  }

  init(_ snapshot: DashboardSnapshot) {
    let context = snapshot.temperatureContext
    // The snapshot's today is its "today" window's day, which Lookout's clock set. A station zone
    // the device does not know places nothing on today's axis, rather than guessing a zone.
    let calendar = TimeZone.station(snapshot.station.tz).map(Calendar.station)
    let todayDay = context.today?.status.firstDay
    let hourToday = { (ms: Int64) -> Double? in
      guard let calendar else { return nil }
      let parts = calendar.dateComponents(
        [.year, .month, .day, .hour, .minute], from: Date(snapshotMs: ms))
      guard let year = parts.year, let month = parts.month, let day = parts.day,
        String(format: "%04d-%02d-%02d", year, month, day) == todayDay
      else { return nil }
      return Double(parts.hour ?? 0) + Double(parts.minute ?? 0) / 60
    }

    now = context.now
    nowHour = context.nowMs.flatMap(hourToday)

    let usual = context.usualBand
    band = (usual?.hours ?? []).map {
      BandHour(x: Double($0.hour) + 0.5, q1: $0.q1, q3: $0.q3, median: $0.median)
    }
    bandHasMiddleHalf = band.contains { $0.q1 != nil && $0.q3 != nil }
    bandLabel = usual.map(Words.bandLabel) ?? ""

    if let ribbon = snapshot.conditionRibbon {
      let slotMs = Int64(ribbon.slotMinutes) * 60_000
      var points: [DayPoint] = []
      var segment = 0
      for (index, temperature) in ribbon.temperatureF.enumerated() {
        guard let x = hourToday(ribbon.startMs + Int64(index) * slotMs) else { continue }
        guard let temperature else {
          segment += 1
          continue
        }
        points.append(DayPoint(x: x, temperature: temperature, segment: segment))
      }
      today = points
    } else {
      today = []
    }

    var rows: [Row] = []
    if let day = context.tenDays.last, day.day == context.today?.status.firstDay {
      rows.append(
        Row(
          name: Words.usualToday, kind: .usual, low: day.usualLow, q1: nil, q3: nil,
          high: day.usualHigh, prorated: false))
    }
    let windows = context.periods + (context.fullHistory.map { [$0] } ?? [])
    rows += windows.filter(\.status.shown).map { period in
      Row(
        name: Words.windowName(period.status.key), kind: .window,
        low: period.low, q1: period.q1, q3: period.q3, high: period.high,
        prorated: period.status.status == "prorated")
    }
    self.rows = rows
    position = context.fullHistory?.position
  }
}

extension TemperatureZoom {
  // TEMPORARY stopgap: the snapshot does not word these yet, so the app words them as the web
  // does. They leave Swift when Lookout puts a label on each window and on the usual band (the
  // draft Lookout issue is on stonematt/lookout-ios#8). Until then this is the one place for them.
  enum Words {
    /// The usual range's row in the windows chart.
    static let usualToday = "Usual today"

    /// A window's name, as the web site words it; a key the app does not know shows as itself.
    static func windowName(_ key: String) -> String {
      windowNames[key] ?? key
    }

    private static let windowNames = [
      "today": "Today", "yesterday": "Yesterday", "7d": "7 days", "30d": "30 days",
      "90d": "90 days", "365d": "365 days", "full_history": "Full history",
    ]

    /// The band's label from its basis, as the web hero words it.
    static func bandLabel(_ band: UsualBand) -> String {
      let lastDays = band.days == 1 ? "your last day" : "your last \(band.days) days"
      switch band.basis {
      case "earlier_years": return "Usual, this week in \(years(band.years))"
      case "median_only": return "Median, \(lastDays)"
      default: return "Usual, \(lastDays)"
      }
    }

    /// `2025`, `2025 and 2024`, `2025, 2024 and 2023`.
    private static func years(_ years: [Int]) -> String {
      let names = years.map(String.init)
      guard let last = names.last, names.count > 1 else { return names.first ?? "" }
      return names.dropLast().joined(separator: ", ") + " and " + last
    }
  }
}
