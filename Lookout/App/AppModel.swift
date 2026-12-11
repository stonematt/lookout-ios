import Foundation
import Observation

/// The app's state: which server it reads, which station it shows, and the snapshot it loaded.
/// Views read it; only its methods change it. The station menu (#7) changes the station through
/// `choose(_:)`; later work extends it with the saved snapshot (#9) and the server list (#10).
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
  private let choices: StationChoiceStore
  private var isLoading = false
  /// Counts the reads started by `load()` and `choose(_:)`. A read applies its result only while
  /// it is the newest, so a slow read never draws over a station chosen after it began.
  @ObservationIgnored private var request = 0

  init(server: LookoutServer, choices: StationChoiceStore = StationChoiceStore()) {
    self.server = server
    self.choices = choices
  }

  /// The snapshot on screen, if one loaded.
  var snapshot: DashboardSnapshot? {
    if case .loaded(let snapshot) = phase { snapshot } else { nil }
  }

  /// Reads the station index, picks the station, and reads its dashboard snapshot. The station is
  /// the one on screen, else the reader's last choice on this server, else the default station.
  /// A snapshot already on screen stays there until the new one arrives.
  func load() async {
    guard !isLoading else { return }
    isLoading = true
    defer { isLoading = false }
    // The index read takes no turn of its own: a station chosen while it runs keeps the screen,
    // and this load then reads the chosen station.
    var thisRequest = request
    if snapshot == nil { phase = .loading }
    do {
      let index = try await server.stationIndex()
      stationIndex = index
      guard thisRequest == request else { return }
      request += 1
      thisRequest = request
      let wanted = station?.mac ?? choices.lastStation(on: server.baseURL)
      let chosen = index.stations.first { $0.mac == wanted } ?? index.defaultStation
      guard let chosen else { throw SnapshotError.unreadable("station index is empty") }
      station = chosen
      try await show(chosen, for: thisRequest)
    } catch {
      fail(error, for: thisRequest)
    }
  }

  /// Shows `station`: keeps it as the reader's choice on this server and reads its dashboard
  /// snapshot. The Overview shows loading until the snapshot arrives.
  func choose(_ station: Station) async {
    guard station != self.station || snapshot == nil else { return }
    request += 1
    let thisRequest = request
    self.station = station
    choices.remember(station, on: server.baseURL)
    phase = .loading
    do {
      try await show(station, for: thisRequest)
    } catch {
      fail(error, for: thisRequest)
    }
  }

  private func show(_ station: Station, for thisRequest: Int) async throws {
    let snapshot = try await server.dashboard(for: station)
    guard thisRequest == request else { return }
    phase = .loaded(snapshot)
  }

  private func fail(_ error: any Error, for thisRequest: Int) {
    // A cancelled read means the view went away: leave the screen as it is. So does a read that a
    // newer one replaced.
    guard thisRequest == request, !(error is CancellationError) else { return }
    phase = .failed(LoadFailure(error))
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
