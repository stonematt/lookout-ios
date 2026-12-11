import Foundation
import Observation

/// The app's state: which server it reads, which station it shows, and the snapshot it loaded.
/// Views read it; only its methods change it. Later work extends it with the station menu (#7),
/// the saved snapshot (#9) and the server list (#10).
@MainActor
@Observable
final class AppModel {
  /// Where the Overview stands.
  enum Phase: Equatable {
    case loading
    case loaded(DashboardSnapshot)
    case failed(LoadFailure)
  }

  private(set) var server: LookoutServer
  private(set) var stationIndex: StationIndex?
  private(set) var station: Station?
  private(set) var phase: Phase = .loading

  init(server: LookoutServer) {
    self.server = server
  }

  /// The snapshot on screen, if one loaded.
  var snapshot: DashboardSnapshot? {
    if case .loaded(let snapshot) = phase { snapshot } else { nil }
  }

  /// Reads the station index, picks the station (the default station unless one is chosen), and
  /// reads its dashboard snapshot.
  func load() async {
    phase = .loading
    do {
      let index = try await server.stationIndex()
      stationIndex = index
      let chosen =
        station.flatMap { index.stations.contains($0) ? $0 : nil } ?? index.defaultStation
      guard let chosen else { throw SnapshotError.unreadable("station index is empty") }
      station = chosen
      phase = .loaded(try await server.dashboard(for: chosen))
    } catch {
      phase = .failed(LoadFailure(error))
    }
  }
}

/// Why the Overview has no snapshot to draw. Each case has its own words on screen.
enum LoadFailure: Equatable, Sendable {
  /// The snapshot's `schema_version` is one this build cannot read: the app needs an update.
  case unsupportedSchemaVersion(Int)
  /// The server could not be reached.
  case unreachable
  /// The server answered, but not with a readable document.
  case unreadable

  init(_ error: any Error) {
    switch error {
    case SnapshotError.unsupportedSchemaVersion(let version):
      self = .unsupportedSchemaVersion(version)
    case TransportError.unreachable: self = .unreachable
    default: self = .unreadable
    }
  }
}
