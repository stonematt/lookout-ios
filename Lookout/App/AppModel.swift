import Foundation
import Observation

/// The app's state: which server it reads, which station it shows, and the snapshot it loaded.
/// Views read it; only its methods change it. The station menu (#7) changes the station through
/// `choose(_:)`. Each read is saved (#9), so a launch or a station choice shows the saved snapshot
/// at once, and a refresh that fails keeps showing it (#23). Settings and the Server submenu (#10) add,
/// remove and switch servers through `add(_:)`, `remove(_:)` and `switch(to:)`; each server keeps
/// its own last station and saved snapshots.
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
  /// The servers the reader added, in order. Never empty, and always holds `server`.
  private(set) var servers: [URL]
  private(set) var stationIndex: StationIndex?
  private(set) var station: Station?
  private(set) var phase: Phase = .loading
  /// Why the snapshot on screen is the saved one: the last read of it failed. Nil while it is the
  /// newest read, or while nothing is on screen. The data-age note words each failure.
  private(set) var refreshFailure: LoadFailure?
  private let choices: StationChoiceStore
  private let saved: SnapshotStore
  private let serverList: ServerListStore
  /// The server a `load()` is running for, so a second load of it waits its turn. A switch clears
  /// it, so the load for the server switched to always starts.
  private var loadingServer: URL?
  /// Counts the loads started, so a load only clears `loadingServer` while it is the newest.
  @ObservationIgnored private var loads = 0
  /// Each listed server's station count, from the station index last read from it.
  private(set) var stationCounts: [URL: Int] = [:]
  /// Counts the reads started by `load()`, `choose(_:)` and `switch(to:)`. A read applies its
  /// result only while it is the newest, so a slow read never draws over a station or a server
  /// chosen after it began.
  @ObservationIgnored private var request = 0

  init(
    server: LookoutServer, choices: StationChoiceStore = StationChoiceStore(),
    saved: SnapshotStore = SnapshotStore(), servers: ServerListStore = ServerListStore()
  ) {
    self.server = server
    self.choices = choices
    self.saved = saved
    self.serverList = servers
    let listed = servers.servers
    self.servers = listed.contains(server.baseURL) ? listed : [server.baseURL] + listed
    for url in self.servers {
      stationCounts[url] = saved.stationIndex(on: url)?.stations.count
    }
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
    let server = self.server
    guard loadingServer != server.baseURL else { return }
    loadingServer = server.baseURL
    loads += 1
    let thisLoad = loads
    defer { if loads == thisLoad { loadingServer = nil } }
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
      stationCounts[server.baseURL] = read.value.stations.count
      // A switch to another server while the index was read leaves this load nothing to do.
      guard server.baseURL == self.server.baseURL else { return }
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

  /// Opens `url`, a listed server: its saved station index, its last station and that station's
  /// saved snapshot show at once, then `load()` reads it. A read still running for the server
  /// left is dropped.
  func `switch`(to url: URL) async {
    guard url != server.baseURL, servers.contains(url) else { return }
    server = LookoutServer(baseURL: url, transport: server.transport)
    serverList.open(url)
    stationIndex = nil
    station = nil
    phase = .loading
    refreshFailure = nil
    request += 1
    loadingServer = nil
    await load()
  }

  /// Adds the server at `address` once it answers with a station index, and keeps that index, so
  /// the list can count its stations. On any failure the list stays as it was. It returns the
  /// server's base URL, and does not open the server.
  @discardableResult
  func add(_ address: String) async throws(AddServerFailure) -> URL {
    let url = try ServerAddress.parse(address)
    guard !servers.contains(url) else { throw .alreadyListed }
    let read: LookoutServer.Read<StationIndex>
    do {
      read = try await LookoutServer(baseURL: url, transport: server.transport).stationIndex()
    } catch {
      throw AddServerFailure(reading: error)
    }
    // Added while this one was read: the list already holds it.
    guard !servers.contains(url) else { throw .alreadyListed }
    saved.saveStationIndex(read.document, on: url)
    stationCounts[url] = read.value.stations.count
    servers.append(url)
    serverList.save(servers)
    return url
  }

  /// Removes `url` from the list. The open server stays, so the list always holds one. The
  /// removed server's last station and saved snapshots stay on disk, for if it is added again.
  func remove(_ url: URL) {
    guard url != server.baseURL else { return }
    servers.removeAll { $0 == url }
    serverList.save(servers)
  }

  /// The station to show from `index`: the one on screen, else the reader's last choice on this
  /// server, else the default station.
  private func pick(from index: StationIndex) -> Station? {
    let wanted = station?.mac ?? choices.lastStation(on: server.baseURL)
    return index.stations.first { $0.mac == wanted } ?? index.defaultStation
  }

  /// Puts the saved snapshot of the station `mac` on screen, or loading when none is saved. A
  /// refresh failure's note stays up over a saved snapshot until a read succeeds.
  private func showSaved(_ mac: String?) {
    if let mac, let snapshot = saved.snapshot(for: mac, on: server.baseURL) {
      phase = .loaded(snapshot)
    } else {
      refreshFailure = nil
      phase = .loading
    }
  }

  private func show(_ station: Station, for thisRequest: Int) async throws {
    // Saved under the server it was read from, even if the reader switched while it was read.
    let server = self.server
    let read = try await server.dashboard(for: station)
    saved.saveSnapshot(read.document, for: station.mac, on: server.baseURL)
    guard thisRequest == request else { return }
    refreshFailure = nil
    phase = .loaded(read.value)
  }

  private func fail(_ error: any Error, for thisRequest: Int) {
    // A cancelled read means the view went away: leave the screen as it is. So does a read that a
    // newer one replaced.
    guard thisRequest == request, !(error is CancellationError) else { return }
    let failure = LoadFailure(error)
    // A saved snapshot on screen stays there, whatever the failure, and the note says why (#23).
    if snapshot != nil {
      refreshFailure = failure
      return
    }
    refreshFailure = nil
    phase = .failed(failure)
  }
}

/// Why a read failed. With no snapshot on screen, the failure view words it; over a saved
/// snapshot, the data-age note does.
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
