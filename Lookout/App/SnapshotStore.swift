import Foundation

/// Where the app keeps the last documents it read from each server, so a launch can show a
/// snapshot before the network answers, and an offline phone still has one to show.
///
/// It keeps each server's station index and, per station, its last dashboard snapshot, keyed by
/// the server's base URL and the station's MAC. It saves the documents as the server sent them and
/// reads them back through `SnapshotDecoder`, so a saved document the app can no longer read (an
/// old `schema_version` after an update) counts as not saved.
struct SnapshotStore: Sendable {
  /// The directory the store writes under.
  let directory: URL

  /// A store under `directory`. The app uses `defaultDirectory`; tests pass a directory of their own.
  init(directory: URL = SnapshotStore.defaultDirectory) {
    self.directory = directory
  }

  /// The app's Caches directory: the saved snapshots are a copy of what the server publishes, so
  /// iOS may clear them when the device runs short of space, and they are not backed up.
  static var defaultDirectory: URL {
    URL.cachesDirectory.appending(path: "Snapshots", directoryHint: .isDirectory)
  }

  /// The station index last saved for `server`, if one was saved and is still readable.
  func stationIndex(on server: URL) -> StationIndex? {
    read(stationIndexFile(on: server)).flatMap { try? SnapshotDecoder.stationIndex(from: $0) }
  }

  /// The dashboard snapshot last saved for the station `mac` on `server`, if one was saved and is
  /// still readable.
  func snapshot(for mac: String, on server: URL) -> DashboardSnapshot? {
    read(dashboardFile(for: mac, on: server)).flatMap { try? SnapshotDecoder.dashboard(from: $0) }
  }

  /// Keeps `document`, a station index as the server sent it, for `server`.
  func saveStationIndex(_ document: Data, on server: URL) {
    write(document, to: stationIndexFile(on: server))
  }

  /// Keeps `document`, a dashboard snapshot as the server sent it, for the station `mac` on
  /// `server`.
  func saveSnapshot(_ document: Data, for mac: String, on server: URL) {
    write(document, to: dashboardFile(for: mac, on: server))
  }

  private func serverDirectory(_ server: URL) -> URL {
    directory.appending(path: Self.fileName(server.absoluteString), directoryHint: .isDirectory)
  }

  private func stationIndexFile(on server: URL) -> URL {
    serverDirectory(server).appending(path: "stations.json")
  }

  private func dashboardFile(for mac: String, on server: URL) -> URL {
    serverDirectory(server).appending(path: "dashboard \(Self.fileName(mac)).json")
  }

  /// `text` made safe as one file name: every character but a letter or digit percent-encoded.
  private static func fileName(_ text: String) -> String {
    text.addingPercentEncoding(withAllowedCharacters: .alphanumerics) ?? text
  }

  private func read(_ file: URL) -> Data? {
    try? Data(contentsOf: file)
  }

  /// Writes atomically, so a crash mid-write never leaves half a document. A save that fails only
  /// costs the next launch its head start, so the error is dropped.
  private func write(_ document: Data, to file: URL) {
    try? FileManager.default.createDirectory(
      at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
    try? document.write(to: file, options: .atomic)
  }
}
