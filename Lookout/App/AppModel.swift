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
  private var isLoading = false

  init(server: LookoutServer) {
    self.server = server
  }

  /// The snapshot on screen, if one loaded.
  var snapshot: DashboardSnapshot? {
    if case .loaded(let snapshot) = phase { snapshot } else { nil }
  }

  /// Reads the station index, picks the station (the default station unless one is chosen), and
  /// reads its dashboard snapshot. A snapshot already on screen stays there until the new one
  /// arrives.
  func load() async {
    guard !isLoading else { return }
    isLoading = true
    defer { isLoading = false }
    if snapshot == nil { phase = .loading }
    do {
      let index = try await server.stationIndex()
      stationIndex = index
      let chosen =
        index.stations.first { $0.mac == station?.mac } ?? index.defaultStation
      guard let chosen else { throw SnapshotError.unreadable("station index is empty") }
      station = chosen
      phase = .loaded(try await server.dashboard(for: chosen))
    } catch is CancellationError {
      // The view went away or a newer load replaced this one: leave the screen as it is.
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
