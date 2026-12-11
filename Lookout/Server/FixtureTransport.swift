#if DEBUG
  import Foundation

  /// A fake server that answers from snapshot copies on disk instead of the network. Tests use it,
  /// and so does the DEBUG launch argument `-LookoutFixtures <directory>` (CONTRIBUTING, "Setup").
  ///
  /// It answers `/stations` with the directory's station index, and `/dashboard?station=<MAC>`
  /// with the dashboard document in the directory for that station. Any other request gets a 404.
  struct FixtureTransport: Transport {
    let responses: [String: Data]

    init(responses: [String: Data]) {
      self.responses = responses
    }

    /// Serves the station index and the dashboard documents found in `directory`. It reads each
    /// file through `SnapshotDecoder`, and skips a file that is neither.
    init(directory: URL) throws {
      var responses: [String: Data] = [:]
      let files = try FileManager.default.contentsOfDirectory(
        at: directory, includingPropertiesForKeys: nil)
      for file in files where file.pathExtension == "json" {
        let data = try Data(contentsOf: file)
        if (try? SnapshotDecoder.stationIndex(from: data)) != nil {
          responses["/stations"] = data
        } else if let snapshot = try? SnapshotDecoder.dashboard(from: data) {
          responses[Self.dashboardKey(mac: snapshot.station.mac)] = data
        }
      }
      self.responses = responses
    }

    static func dashboardKey(mac: String) -> String { "/dashboard?station=\(mac)" }

    func get(_ url: URL) async throws -> Data {
      guard let components = URLComponents(url: url, resolvingAgainstBaseURL: false) else {
        throw TransportError.status(400)
      }
      let key = components.path + (components.query.map { "?\($0)" } ?? "")
      guard let data = responses[key.removingPercentEncoding ?? key] else {
        throw TransportError.status(404)
      }
      return data
    }
  }
#endif
