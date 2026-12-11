import Foundation
import Observation

/// The app's state: which server it reads, which station it shows, and the snapshot it loaded.
/// Views read it; only its methods change it. The station menu (#7) changes the station through
/// `choose(_:)`. Each read is saved (#9), so a launch or a station choice shows the saved snapshot
/// at once, and an offline phone keeps showing it. The server list (#10) extends it next.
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
  /// True while the snapshot on screen is the saved one because the server could not be reached.
  private(set) var isOffline = false
  private let choices: StationChoiceStore
  private let saved: SnapshotStore
  private var isLoading = false
  /// Counts the reads started by `load()` and `choose(_:)`. A read applies its result only while
  /// it is the newest, so a slow read never draws over a station chosen after it began.
  @ObservationIgnored private var request = 0

  init(
    server: LookoutServer, choices: StationChoiceStore = StationChoiceStore(),
    saved: SnapshotStore = SnapshotStore()
  ) {
    self.server = server
    self.choices = choices
    self.saved = saved
  }

  /// The snapshot on screen, if one loaded.
  var snapshot: DashboardSnapshot? {
    if case .loaded(let snapshot) = phase { snapshot } else { nil }
  }

  /// Reads the station index, picks the station, and reads its dashboard snapshot. The station is
  /// the one on screen, else the reader's last choice on this server, else the default station.
  /// A snapshot already on screen stays there until the new one arrives. With none on screen, the
  /// saved one shows first, from the saved station index.
  func load() async {
    guard !isLoading else { return }
    isLoading = true
    defer { isLoading = false }
    // The index read takes no turn of its own: a station chosen while it runs keeps the screen,
    // and this load then reads the chosen station.
    var thisRequest = request
    if snapshot == nil {
      if stationIndex == nil { stationIndex = saved.stationIndex(on: server.baseURL) }
      if station == nil, let stationIndex { station = pick(from: stationIndex) }
      showSaved(station?.mac ?? choices.lastStation(on: server.baseURL))
    }
    do {
      let read = try await server.stationIndex()
      saved.saveStationIndex(read.document, on: server.baseURL)
      stationIndex = read.value
      guard thisRequest == request else { return }
      request += 1
      thisRequest = request
      guard let chosen = pick(from: read.value) else {
        throw SnapshotError.unreadable("station index is empty")
      }
      station = chosen
      if snapshot?.station.mac != chosen.mac { showSaved(chosen.mac) }
      try await show(chosen, for: thisRequest)
    } catch {
      fail(error, for: thisRequest)
    }
  }

  /// Shows `station`: keeps it as the reader's choice on this server and reads its dashboard
  /// snapshot. Its saved snapshot shows until the new one arrives; with none saved, loading shows.
  func choose(_ station: Station) async {
    guard station != self.station || snapshot == nil else { return }
    request += 1
    let thisRequest = request
    self.station = station
    choices.remember(station, on: server.baseURL)
    showSaved(station.mac)
    do {
      try await show(station, for: thisRequest)
    } catch {
      fail(error, for: thisRequest)
    }
  }

  /// The station to show from `index`: the one on screen, else the reader's last choice on this
  /// server, else the default station.
  private func pick(from index: StationIndex) -> Station? {
    let wanted = station?.mac ?? choices.lastStation(on: server.baseURL)
    return index.stations.first { $0.mac == wanted } ?? index.defaultStation
  }

  /// Puts the saved snapshot of the station `mac` on screen, or loading when none is saved. An
  /// offline note stays up over a saved snapshot until a read reaches the server.
  private func showSaved(_ mac: String?) {
    if let mac, let snapshot = saved.snapshot(for: mac, on: server.baseURL) {
      phase = .loaded(snapshot)
    } else {
      isOffline = false
      phase = .loading
    }
  }

  private func show(_ station: Station, for thisRequest: Int) async throws {
    let read = try await server.dashboard(for: station)
    saved.saveSnapshot(read.document, for: station.mac, on: server.baseURL)
    guard thisRequest == request else { return }
    isOffline = false
    phase = .loaded(read.value)
  }

  private func fail(_ error: any Error, for thisRequest: Int) {
    // A cancelled read means the view went away: leave the screen as it is. So does a read that a
    // newer one replaced.
    guard thisRequest == request, !(error is CancellationError) else { return }
    let failure = LoadFailure(error)
    // Offline with a saved snapshot on screen: keep it, and say so.
    if failure == .unreachable, snapshot != nil {
      isOffline = true
      return
    }
    isOffline = false
    phase = .failed(failure)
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
