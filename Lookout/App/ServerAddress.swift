import Foundation

/// Turns the address a reader types into a server's base URL, before the app reads it.
enum ServerAddress {
  /// The base URL `text` names: `https`, a host, any port and any path, without a trailing slash,
  /// a user name or password, a query or a fragment. A bare host gets `https://`. An `http` address is refused: the app reads servers
  /// over HTTPS only, as App Transport Security requires by default.
  static func parse(_ text: String) throws(AddServerFailure) -> URL {
    let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !trimmed.isEmpty else { throw .notAnAddress }
    let withScheme = trimmed.contains("://") ? trimmed : "https://" + trimmed
    guard var components = URLComponents(string: withScheme) else { throw .notAnAddress }
    switch components.scheme?.lowercased() {
    case "https": break
    case "http": throw .notHTTPS
    default: throw .notAnAddress
    }
    guard let host = components.host, !host.isEmpty, !host.contains(" ") else {
      throw .notAnAddress
    }
    components.scheme = "https"
    components.host = host.lowercased()
    components.user = nil
    components.password = nil
    components.query = nil
    components.fragment = nil
    while components.path.hasSuffix("/") { components.path.removeLast() }
    guard let url = components.url else { throw .notAnAddress }
    return url
  }
}

/// Why a server was not added. The list stays as it was. Each case has its own words in Settings.
enum AddServerFailure: Error, Equatable {
  /// The text is not a web address.
  case notAnAddress
  /// The address starts with `http://`.
  case notHTTPS
  /// The server is in the list already.
  case alreadyListed
  /// Nothing answered at the address.
  case unreachable
  /// Something answered, but not with a station index.
  case notAStationIndex
  /// A station index answered, in a `schema_version` this build cannot read.
  case unsupportedSchemaVersion(Int)

  init(reading error: any Error) {
    switch error {
    case TransportError.unreachable: self = .unreachable
    case SnapshotError.unsupportedSchemaVersion(let version):
      self = .unsupportedSchemaVersion(version)
    default: self = .notAStationIndex
    }
  }
}
