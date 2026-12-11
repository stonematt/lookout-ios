import SwiftUI

/// What the Overview shows when it has no snapshot to draw. Never a partial snapshot.
struct LoadFailureView: View {
  let failure: LoadFailure

  var body: some View {
    VStack(alignment: .leading, spacing: .token(.s2)) {
      Text(title)
        .lexend(.findingPhone, relativeTo: .headline)
        .foregroundStyle(Color.token(.ink))
      Text(detail)
        .lexend(.body)
        .foregroundStyle(Color.token(.ink2))
    }
    .padding(.token(.tilePadPhone))
    .frame(maxWidth: .infinity, alignment: .leading)
    .background(
      Color.token(.tile),
      in: RoundedRectangle(cornerRadius: .token(.radiusTilePhone), style: .continuous))
  }

  private var title: String {
    switch failure {
    case .unsupportedSchemaVersion: "This server needs a newer app"
    case .unreachable: "Could not reach the server"
    case .unreadable: "Could not read the snapshot"
    }
  }

  private var detail: String {
    switch failure {
    case .unsupportedSchemaVersion(let version):
      "The server sends document version \(version), which this version of the app cannot read."
    case .unreachable: "Check the connection, then pull to try again."
    case .unreadable: "The server answered, but not with a snapshot this app can read."
    }
  }
}
