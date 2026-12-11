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
  /// The rain event still under way; null when no event is open. The one "raining now" decision.
  let activeRainEvent: ActiveRainEvent?
  /// Last rain and the now story (Lookout ADR-0011).
  let rainNow: RainNow
  /// The Rain Events tab; the app reads only the open event's curve.
  let rainEvents: RainEvents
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

  /// The period Lookout keys `today`.
  var today: TemperaturePeriod? { periods.first { $0.status.key == "today" } }
}

/// One window of the temperature context (today, yesterday, 7d, ...).
struct TemperaturePeriod: Decodable, Sendable, Equatable {
  let status: GapStatus
  let low: Double?
  let high: Double?
}

/// Lookout's gap status for a window.
struct GapStatus: Decodable, Sendable, Equatable {
  let key: String
}

/// The usual band for the time of day, from earlier years.
struct UsualBand: Decodable, Sendable, Equatable {
  /// How far now sits from the usual median for this hour; null when Lookout could not say.
  let nowDelta: UsualNow?
}

/// Now against the usual median, as Lookout computed it.
struct UsualNow: Decodable, Sendable, Equatable {
  /// The station-local hour, 0 to 23.
  let hour: Int
  let deltaF: Int
}

/// The rain event still under way, open in the Event Catalog.
struct ActiveRainEvent: Decodable, Sendable, Equatable {
  let startMs: Int64
  /// Its rain so far: the live `eventrainin`.
  let totalIn: Double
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
}

/// The Rain Events tab. Only the open event's curve is decoded.
struct RainEvents: Decodable, Sendable, Equatable {
  /// The curve of the live event; null when no event is live.
  let openCurve: EventCurve?
}

/// One event's readings as parallel arrays, oldest first.
struct EventCurve: Decodable, Sendable, Equatable {
  let startMs: Int64
  /// Its end, or the newest reading while it is open.
  let endMs: Int64
  let tMs: [Int64]
  /// The event rain so far at each reading; null where it is not known.
  let eventIn: [Double?]
  /// The gap before a reading when over 10 minutes, else null.
  let gapMinutes: [Double?]
}
