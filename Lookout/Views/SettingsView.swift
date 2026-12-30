import SwiftUI

/// Settings, a sheet from the gear in the nav bar: the Lookout servers the reader added, with the
/// open one checked, and a field to add another. Tapping a server opens it; a swipe removes one,
/// except the open server, so the list always holds one. The list ends with a link to the privacy
/// policy, and the app's version and build number.
///
/// It is a stock grouped list in system colours, as the prototype board draws it: Settings is
/// system chrome, not a Lookout surface, so it takes no colour tokens (CONTRIBUTING, "Design").
/// Its error glyph is the system red, as the board's is.
struct SettingsView: View {
  /// The app's privacy policy. It covers the app, so it is this page whichever server is open.
  static let privacyPolicy = URL(string: "https://lookout.stonecover.com/privacy")!

  let model: AppModel

  @Environment(\.dismiss) private var dismiss
  @State private var address = ""
  @State private var isChecking = false
  @State private var outcome: Outcome?

  /// What the last add came to: the server added, or why it was not.
  enum Outcome: Equatable {
    case added(URL, stations: Int)
    case failed(AddServerFailure)
  }

  var body: some View {
    NavigationStack {
      Form {
        Section {
          ForEach(model.servers, id: \.self) { server in
            row(server)
          }
        } header: {
          Text("Lookout servers")
        } footer: {
          Text(
            "The app keeps each server's last station and saved snapshot. Tap a server to switch. Swipe a row to remove it."
          )
        }
        Section {
          addField
        } header: {
          Text("Add server")
        } footer: {
          addFooter
        }
        Section {
          // Opens in the browser: the app has no web view (ADR-0003).
          Link("Privacy policy", destination: Self.privacyPolicy)
            // On iOS 26.5 a `Link` in a list has the button trait, not the link one (27.2 has the link).
            .accessibilityAddTraits(.isLink)
            .accessibilityRemoveTraits(.isButton)
        }
        // Its own section: below the sections above, with both rows in one, the accessibility audit
        // reports the second row as not scaling with Dynamic Type, though it does scale.
        Section {
          LabeledContent("Version", value: AppVersion.installed.text)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(AppVersion.installed.spokenText)
        }
      }
      .navigationTitle("Settings")
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarItem(placement: .confirmationAction) {
          Button("Done") { dismiss() }
        }
      }
    }
  }

  private func row(_ server: URL) -> some View {
    let isOpen = server == model.server.baseURL
    return Button {
      dismiss()
      Task { await model.switch(to: server) }
    } label: {
      HStack {
        VStack(alignment: .leading) {
          // At the largest text sizes a host wraps after a dot, never with a hyphen inside a name.
          Text(Format.server(server).replacing(".", with: ".\u{200B}"))
            .foregroundStyle(.primary)
            .accessibilityLabel(Format.server(server))
          if let count = model.stationCounts[server] {
            Text(Format.stations(count)).font(.footnote).foregroundStyle(.secondary)
          }
        }
        Spacer()
        if isOpen {
          Image(systemName: "checkmark").fontWeight(.semibold).foregroundStyle(Color.accentColor)
            .accessibilityHidden(true)
        }
      }
    }
    // A row reads as a list row, not a link: the label keeps the system label colours.
    .tint(.primary)
    .accessibilityAddTraits(isOpen ? .isSelected : [])
    .swipeActions {
      // The open server has no Delete: removing it would leave the Overview with no server.
      if !isOpen {
        Button("Delete", role: .destructive) { model.remove(server) }
      }
    }
  }

  private var addField: some View {
    HStack {
      TextField("Server address", text: $address, prompt: Text("https://"))
        // A web address: no capitals, no autocorrect, and the URL keyboard with its `.` and `/`.
        .keyboardType(.URL)
        .textInputAutocapitalization(.never)
        .autocorrectionDisabled()
        .textContentType(.URL)
        .submitLabel(.done)
        .onSubmit(add)
        .disabled(isChecking)
      if isChecking {
        ProgressView()
      } else if case .failed = outcome {
        Image(systemName: "exclamationmark.circle").foregroundStyle(.red)
          .accessibilityHidden(true)
      }
    }
  }

  @ViewBuilder
  private var addFooter: some View {
    VStack(alignment: .leading, spacing: .token(.s3)) {
      switch outcome {
      case .added(let server, let stations):
        Text("**Added \(Format.server(server))** (\(Format.stations(stations))).")
      case .failed(let failure):
        Text(Self.words(for: failure))
      case nil:
        EmptyView()
      }
      // As the board draws it, a failure stands alone: its words already say what to do.
      if case .failed = outcome {
      } else {
        Text(
          "The address of a Lookout server. It is added once the app can read its stations.")
      }
    }
  }

  /// Checks the typed address by reading its station index, and adds it if that works.
  private func add() {
    guard !isChecking else { return }
    isChecking = true
    let submitted = address
    Task {
      do throws(AddServerFailure) {
        let added = try await model.add(submitted)
        outcome = .added(added, stations: model.stationCounts[added] ?? 0)
        if address == submitted { address = "" }
      } catch {
        outcome = .failed(error)
      }
      isChecking = false
    }
  }

  /// Why a server was not added, and what to do about it, in the board's words.
  static func words(for failure: AddServerFailure) -> AttributedString {
    let (problem, recovery): (String, String) =
      switch failure {
      case .notHTTPS:
        (
          "This address starts with http://.",
          "Lookout servers are read over https:// only. Change it to https:// and try again."
        )
      case .notAnAddress:
        ("This is not a web address.", "Check the spelling.")
      case .alreadyListed:
        ("This server is already in your list.", "Tap it above to switch to it.")
      case .unreachable:
        (
          "Could not read a station index from this address.",
          "It did not answer. Check the spelling and the connection, then try again."
        )
      case .notAStationIndex:
        (
          "Could not read a station index from this address.",
          "Check the spelling and that it starts with https://."
        )
      case .unsupportedSchemaVersion(let version):
        (
          "This server sends station index version \(version).",
          "This version of the app cannot read it."
        )
      }
    var problemText = AttributedString(problem)
    problemText.inlinePresentationIntent = .stronglyEmphasized
    return problemText + AttributedString(" \(recovery) Your list is unchanged.")
  }
}
