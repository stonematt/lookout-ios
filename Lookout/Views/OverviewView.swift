import SwiftUI

/// The Overview of one station: a thin composition of its tiles. Each tile is its own view and
/// takes decoded values; this view only places them.
struct OverviewView: View {
  let model: AppModel
  /// Settings is open. A DEBUG build opens it at launch with `-LookoutSettings YES`, so the
  /// simulator reaches it without a tap (CONTRIBUTING, "Setup").
  @State private var isShowingSettings: Bool

  init(model: AppModel, isShowingSettings: Bool = false) {
    self.model = model
    _isShowingSettings = State(initialValue: isShowingSettings)
  }

  /// The nav bar's title: the station's name, or the app's until it is known. Never empty: on the
  /// first launch an empty large title stays collapsed once the name arrives, and iOS then fades
  /// the live line, which sits right under the nav bar.
  static func title(for model: AppModel) -> String {
    model.station.map(StationMenu.name(of:)) ?? model.snapshot?.station.name ?? "Lookout"
  }

  var body: some View {
    NavigationStack {
      ScrollView {
        VStack(spacing: .token(.s4)) {
          switch model.phase {
          case .loading:
            ProgressView().frame(maxWidth: .infinity).padding(.top, .token(.s4))
          case .failed(let failure):
            LoadFailureView(failure: failure)
          case .loaded(let snapshot):
            DataAgeNote(
              observedAtMs: snapshot.observedAtMs,
              timeZone: TimeZone.station(snapshot.station.tz),
              refreshFailure: model.refreshFailure)
            NowTile(snapshot: snapshot)
            RainTile(snapshot: snapshot)
          }
        }
        .padding(.horizontal, .token(.gutter))
        .padding(.bottom, .token(.s4))
      }
      .background(Color.token(.ground))
      .navigationTitle(Self.title(for: model))
      .refreshable { await model.load() }
      .toolbar {
        ToolbarItem(placement: .topBarTrailing) {
          Button("Settings", systemImage: "gearshape") { isShowingSettings = true }
        }
        ToolbarItem(placement: .topBarTrailing) {
          StationMenu(
            stations: model.stationIndex?.stations ?? [], current: model.station,
            servers: model.servers, currentServer: model.server.baseURL,
            stationCounts: model.stationCounts,
            choose: { station in Task { await model.choose(station) } },
            open: { server in Task { await model.switch(to: server) } })
        }
      }
      .sheet(isPresented: $isShowingSettings) { SettingsView(model: model) }
    }
    .task { await model.load() }
    #if DEBUG
      .onAppear(perform: StationMenuAtLaunch.openIfAsked)
    #endif
  }
}
