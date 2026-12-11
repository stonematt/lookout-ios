import Foundation

// The temperature zoom's parts of the snapshot, under the snapshot contract
// (`lookout/snapshot/model.py`). Kept beside `DashboardSnapshot.swift`, which holds the types
// they hang from.

/// One station-local hour of the usual band.
struct UsualHour: Decodable, Sendable, Equatable {
  let hour: Int
  let median: Double?
  /// The middle half's edges; null with no readings, and always for basis "median_only".
  let q1: Double?
  let q3: Double?
}

/// One day of the ten-day list, against its usual.
struct TemperatureDay: Decodable, Sendable, Equatable {
  /// The station-local day, "YYYY-MM-DD".
  let day: String
  /// The median daily low in earlier years; null with none.
  let usualLow: Double?
  /// The median daily high in earlier years.
  let usualHigh: Double?
}

/// The last 48 hours in slots. Slot `i` starts `i * slotMinutes` minutes after `startMs`; the last
/// slot holds the newest observation. A null value is a slot with no reading.
struct ConditionRibbon: Decodable, Sendable, Equatable {
  let startMs: Int64
  let slotMinutes: Int
  let temperatureF: [Double?]
}
