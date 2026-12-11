import Foundation

/// One Lookout server: where its documents live and how to read them.
///
/// The paths are Lookout's current site paths. They are a sanctioned stopgap until
/// stonematt/lookout#802 ships client paths under `/api/v1`.
struct LookoutServer: Sendable {
  /// The server a fresh install reads.
  static let defaultURL = URL(string: "https://lookout.stonecover.com")!

  let baseURL: URL
  let transport: any Transport

  init(baseURL: URL = LookoutServer.defaultURL, transport: any Transport = URLSessionTransport()) {
    self.baseURL = baseURL
    self.transport = transport
  }

  /// A document read from the server: decoded, with the bytes it was decoded from, so the app can
  /// save them as they came.
  struct Read<Value: Sendable>: Sendable {
    let value: Value
    let document: Data
  }

  /// Reads the server's station index (`/stations`).
  func stationIndex() async throws -> Read<StationIndex> {
    let document = try await transport.get(stationIndexURL)
    return Read(value: try SnapshotDecoder.stationIndex(from: document), document: document)
  }

  /// Reads the dashboard snapshot of one station (`/dashboard?station=<MAC>`).
  func dashboard(for station: Station) async throws -> Read<DashboardSnapshot> {
    let document = try await transport.get(dashboardURL(for: station))
    return Read(value: try SnapshotDecoder.dashboard(from: document), document: document)
  }

  var stationIndexURL: URL {
    baseURL.appending(path: "stations")
  }

  func dashboardURL(for station: Station) -> URL {
    baseURL.appending(path: "dashboard").appending(queryItems: [
      URLQueryItem(name: "station", value: station.mac)
    ])
  }
}
