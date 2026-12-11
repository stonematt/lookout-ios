import SwiftUI

/// The Overview of one station: a thin composition of its tiles. Each tile is its own view and
/// takes decoded values; this view only places them.
struct OverviewView: View {
  let model: AppModel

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
              timeZone: TimeZone(identifier: snapshot.station.tz),
              isOffline: model.isOffline)
            NowTile(snapshot: snapshot)
            RainTile(snapshot: snapshot)
          }
        }
        .padding(.horizontal, .token(.gutter))
        .padding(.bottom, .token(.s4))
      }
      .background(Color.token(.ground))
      .navigationTitle(
        model.station.map(StationMenu.name(of:)) ?? model.snapshot?.station.name ?? ""
      )
      .refreshable { await model.load() }
      .toolbar {
        ToolbarItem(placement: .topBarTrailing) {
          StationMenu(stations: model.stationIndex?.stations ?? [], current: model.station) {
            station in Task { await model.choose(station) }
          }
        }
      }
    }
    .task { await model.load() }
  }
}
