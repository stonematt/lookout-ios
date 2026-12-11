import Foundation

/// Why a document could not be read as the snapshot contract describes it.
enum SnapshotError: Error, Equatable {
  /// The document's `schema_version` is one this build cannot read.
  case unsupportedSchemaVersion(Int)
  /// The document is not the kind asked for (for example an error body, or another document).
  case wrongKind(String?)
  /// The document claims a readable version but does not match the contract.
  case unreadable(String)
}

/// Decodes Lookout's documents into the app's types. The only code that reads raw JSON.
///
/// The version rules follow Lookout ADR-0008 and the web reader (`web/src/snapshot.ts`): a reader
/// accepts schema versions N and N−1. Unknown fields are ignored, so an additive Lookout change
/// never breaks the app.
enum SnapshotDecoder {
  /// The dashboard `schema_version`s this build reads: N and N−1, as the web reader accepts.
  static let dashboardSchemaVersions: Set<Int> = [4, 5]
  /// The station index has its own version, checked strictly as the web reader does.
  static let stationIndexSchemaVersions: Set<Int> = [1]

  static func dashboard(from data: Data) throws -> DashboardSnapshot {
    try decode(
      DashboardSnapshot.self, from: data, kind: "dashboard", versions: dashboardSchemaVersions)
  }

  static func stationIndex(from data: Data) throws -> StationIndex {
    let index = try decode(
      StationIndex.self, from: data, kind: "station_index", versions: stationIndexSchemaVersions)
    guard !index.stations.isEmpty else { throw SnapshotError.unreadable("station index is empty") }
    return index
  }

  private struct Head: Decodable {
    let schemaVersion: Int?
    let kind: String?
  }

  private static func decode<T: Decodable>(
    _ type: T.Type, from data: Data, kind: String, versions: Set<Int>
  ) throws -> T {
    let decoder = JSONDecoder()
    decoder.keyDecodingStrategy = .convertFromSnakeCase
    let head: Head
    do {
      head = try decoder.decode(Head.self, from: data)
    } catch {
      throw SnapshotError.unreadable("not a Lookout document")
    }
    guard head.kind == kind else { throw SnapshotError.wrongKind(head.kind) }
    guard let version = head.schemaVersion else {
      throw SnapshotError.unreadable("no schema_version")
    }
    guard versions.contains(version) else { throw SnapshotError.unsupportedSchemaVersion(version) }
    do {
      return try decoder.decode(T.self, from: data)
    } catch {
      throw SnapshotError.unreadable(String(describing: error))
    }
  }
}
