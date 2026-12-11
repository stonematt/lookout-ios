import Foundation

/// The dashboard snapshot of one station (`/dashboard?station=<MAC>`), under the snapshot contract
/// (`lookout/snapshot/model.py`, Lookout ADR-0008). Only the parts the app draws are decoded;
/// every other field is ignored.
struct DashboardSnapshot: Decodable, Sendable, Equatable {
  let schemaVersion: Int
  let station: SnapshotStation
  let builtAtMs: Int64
  /// When the newest reading was taken; null when the station has none.
  let observedAtMs: Int64?
  let current: Current
  let temperatureContext: TemperatureContext
  /// Last rain and the now story (Lookout ADR-0011).
  let rainNow: RainNow
  /// The last 48 hours in slots; null without readings. The temperature zoom draws today from it.
  let conditionRibbon: ConditionRibbon?
}

/// The station a snapshot is for.
struct SnapshotStation: Decodable, Sendable, Equatable {
  let mac: String
  let name: String?
  let tz: String
}

/// The current reading. Every value may be null, and a null stays visible as missing.
struct Current: Decodable, Sendable, Equatable {
  let temperatureF: Double?
  let feelsLikeF: Double?
  let dewPointF: Double?
  let humidityPct: Double?
  let rainTodayIn: Double?
  let tempTrend: String?
}

/// The temperature context: the windows and the usual band, as Lookout decided them.
struct TemperatureContext: Decodable, Sendable, Equatable {
  let periods: [TemperaturePeriod]
  /// Always sent by Lookout today; optional because the web reader treats it so for older snapshots.
  let usualBand: UsualBand?
  /// The current temperature, the windows' now rule; null without a reading.
  let now: Double?
  /// When `now` was observed.
  let nowMs: Int64?
  /// The last ten station-local days, oldest first, ending today.
  let tenDays: [TemperatureDay]
  /// The Full history window, from the archive's first day; null for an empty archive. Optional
  /// because the web reader treats it so for older snapshots.
  let fullHistory: TemperaturePeriod?

  /// The period Lookout keys `today`.
  var today: TemperaturePeriod? { periods.first { $0.status.key == "today" } }
}

/// One window of the temperature context (today, yesterday, 7d, ...).
struct TemperaturePeriod: Decodable, Sendable, Equatable {
  let status: GapStatus
  let low: Double?
  let high: Double?
  /// The middle half's low edge, the 25th percentile.
  let q1: Double?
  /// The middle half's high edge, the 75th percentile.
  let q3: Double?
  /// Where now sits against the middle half: "above", "below" or "inside"; null when unknown.
  let position: String?
}

/// Lookout's gap status for a window.
struct GapStatus: Decodable, Sendable, Equatable {
  let key: String
  /// Its first station-local day, "YYYY-MM-DD".
  let firstDay: String
  /// "valid", "prorated" (shown with ≈) or "invalid" (no value).
  let status: String
  /// Whether the record is deep enough to show it; a window that is not shown is hidden.
  let shown: Bool
}

/// The usual band for the time of day, from earlier years.
struct UsualBand: Decodable, Sendable, Equatable {
  /// Which days the band is over: "earlier_years", "recent_days" or "median_only".
  let basis: String
  /// The earlier years used, newest first; empty unless the basis is "earlier_years".
  let years: [Int]
  /// How many counted days the band is over.
  let days: Int
  /// The 24 station-local hours, 0 to 23 in order.
  let hours: [UsualHour]
  /// How far now sits from the usual median for this hour; null when Lookout could not say.
  let nowDelta: UsualNow?
}

/// Now against the usual median, as Lookout computed it.
struct UsualNow: Decodable, Sendable, Equatable {
  /// The station-local hour, 0 to 23.
  let hour: Int
  let deltaF: Int
}

/// Last rain and the now story. Outside the story (last rain over 3 hours before the build)
/// `raining` is false and the event values are null.
struct RainNow: Decodable, Sendable, Equatable {
  /// Last rain: the newest gauge tip; null when no reading shows one.
  let lastRainMs: Int64?
  /// Whether last rain is within 30 minutes of the build, as Lookout decided it.
  let raining: Bool
  /// The current event's start: the live event, else the newest ended event that holds last rain.
  let eventStartMs: Int64?
  /// That event's rain; null when `eventStartMs` is.
  let eventTotalIn: Double?
  /// The story's chart; null outside the now story.
  let last3Hours: RainSlots?
}

/// The now story's chart: the 3 hours up to the build in slots of `slotMinutes`, oldest first.
/// Slot `i` starts `i * slotMinutes` after `startMs`; the last slot ends at the build.
struct RainSlots: Decodable, Sendable, Equatable {
  let startMs: Int64
  let slotMinutes: Int
  /// Each slot's rain; null for a slot with no reading (missing, never dry).
  let rainIn: [Double?]
  /// The event's running total at each slot's end, ending at the event total; null for a slot
  /// that ends before the event's start, and for every slot when no event holds last rain.
  let totalIn: [Double?]
}
