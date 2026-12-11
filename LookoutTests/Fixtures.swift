import Foundation

/// The checked-in copies of Lookout's documents (`LookoutTests/Fixtures`). Tests read only these,
/// never `../lookout` or the network. Refresh them with `scripts/refresh-snapshot-copies.sh`.
enum Fixtures {
  private final class BundleToken {}

  /// The root of the copies inside the test bundle.
  static let root: URL = Bundle(for: BundleToken.self).url(
    forResource: "Fixtures", withExtension: nil)!

  /// The live copies from `prototype/first-release` (schema v5, Dec 9 2026).
  static let liveDirectory = root.appending(path: "live")

  /// The live dashboard documents: Lookout Post and Salmon Run.
  static let liveDashboards = ["live/dashboard.json", "live/dashboard-salmon-run.json"]

  /// Lookout's dashboard goldens.
  static let goldenDashboards = ["dry", "raining", "seasoned"].map {
    "golden/snapshots/\($0).dashboard.json"
  }

  /// Lookout's station index goldens.
  static let goldenStationIndexes = ["dry", "raining", "seasoned"].map {
    "golden/stations/\($0).stations.json"
  }

  static func data(_ path: String) throws -> Data {
    try Data(contentsOf: root.appending(path: path))
  }

  /// A copy of a document with one top-level change, for the error paths. The rest of the
  /// document stays the real one.
  static func data(_ path: String, changing change: (inout [String: Any]) -> Void) throws -> Data {
    var object = try JSONSerialization.jsonObject(with: data(path)) as! [String: Any]
    change(&object)
    return try JSONSerialization.data(withJSONObject: object)
  }
}
