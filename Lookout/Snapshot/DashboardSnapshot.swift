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
  let status: String
}

/// The usual band for the time of day, from earlier years.
struct UsualBand: Decodable, Sendable, Equatable {
  let years: [Int]
  /// How far now sits from the usual median for this hour; null when Lookout could not say.
  let nowDelta: UsualNow?
}

/// Now against the usual median, as Lookout computed it.
struct UsualNow: Decodable, Sendable, Equatable {
  /// The station-local hour, 0 to 23.
  let hour: Int
  let deltaF: Int
}
