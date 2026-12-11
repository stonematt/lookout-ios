import Foundation

/// Lookout's station index (`/stations`): the stations a reader can show (ADR-0004).
/// The first station is the default station.
struct StationIndex: Decodable, Sendable, Equatable {
  let schemaVersion: Int
  let builtAtMs: Int64
  let stations: [Station]

  /// The default station: the first in the index, as on the web.
  var defaultStation: Station? { stations.first }
}

/// One station of the station index.
struct Station: Decodable, Sendable, Equatable, Hashable {
  let mac: String
  /// The name as the station index spells it; Lookout may leave it null.
  let name: String?
  let tz: String
  let newestReadingMs: Int64?
  let archiveStartMs: Int64?
}
