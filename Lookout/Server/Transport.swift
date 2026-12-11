import Foundation

/// Fetches the bytes at a URL. The one network seam: the only code that makes a network request
/// is a `Transport`. Tests and the DEBUG fixture launch argument swap in `FixtureTransport`.
protocol Transport: Sendable {
  func get(_ url: URL) async throws -> Data
}

/// Why a server read failed before any decoding.
enum TransportError: Error, Equatable {
  /// The server answered with a status other than 200.
  case status(Int)
  /// The request did not complete: offline, timed out, or the host did not answer.
  case unreachable
}

/// The real network, through `URLSession`.
struct URLSessionTransport: Transport {
  var session: URLSession = .shared

  func get(_ url: URL) async throws -> Data {
    let data: Data
    let response: URLResponse
    do {
      (data, response) = try await session.data(from: url)
    } catch let error as URLError where error.code == .cancelled {
      throw CancellationError()
    } catch is CancellationError {
      throw CancellationError()
    } catch {
      throw TransportError.unreachable
    }
    let status = (response as? HTTPURLResponse)?.statusCode ?? 0
    guard status == 200 else { throw TransportError.status(status) }
    return data
  }
}

#if DEBUG
  /// A server that never answers, as when the phone is offline. Tests use it, and so does the DEBUG
  /// launch argument `-LookoutOffline` (CONTRIBUTING, "Setup").
  struct UnreachableTransport: Transport {
    func get(_ url: URL) async throws -> Data { throw TransportError.unreachable }
  }

  /// A server that answers every read with a 500. Tests use it, and so does the DEBUG launch
  /// argument `-LookoutServerError` (CONTRIBUTING, "Setup").
  struct ServerErrorTransport: Transport {
    func get(_ url: URL) async throws -> Data { throw TransportError.status(500) }
  }
#endif
