#if DEBUG
  import Foundation

  /// A fake server that answers from snapshot copies on disk instead of the network. Tests use it,
  /// and so does the DEBUG launch argument `-LookoutFixtures <directory>` (CONTRIBUTING, "Setup").
  ///
  /// It answers `/stations` with `stations.json`, and `/dashboard?station=<MAC>` with the dashboard
  /// document in the directory whose `station.mac` matches. Any other request gets a 404.
  struct FixtureTransport: Transport {
    let responses: [String: Data]

    init(responses: [String: Data]) {
      self.responses = responses
    }

    /// Serves the station index and the dashboard documents found in `directory`.
    init(directory: URL) throws {
      var responses: [String: Data] = [:]
      let files = try FileManager.default.contentsOfDirectory(
        at: directory, includingPropertiesForKeys: nil)
      for file in files where file.pathExtension == "json" {
        let data = try Data(contentsOf: file)
        guard let head = try? JSONDecoder().decode(Head.self, from: data) else { continue }
        switch head.kind {
        case "station_index": responses["/stations"] = data
        case "dashboard":
          if let mac = head.station?.mac { responses[Self.dashboardKey(mac: mac)] = data }
        default: continue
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

    private struct Head: Decodable {
      struct Station: Decodable { let mac: String }
      let kind: String?
      let station: Station?
    }
  }
#endif
