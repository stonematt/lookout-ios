import SwiftUI

/// The now tile, the Overview's hero: the current reading on the now surface.
/// It draws what the snapshot says and decides nothing.
struct NowTile: View {
  let snapshot: DashboardSnapshot

  /// Whether the temperature zoom is pushed. A DEBUG build opens it at launch with
  /// `-LookoutTemperatureZoom YES`, so the simulator can reach it without a tap.
  @State private var showsZoom = false

  private var today: TemperaturePeriod? { snapshot.temperatureContext.today }

  var body: some View {
    VStack(alignment: .leading, spacing: .token(.s3)) {
      ViewThatFits(in: .horizontal) {
        HStack(alignment: .top) {
          temperature
          Spacer(minLength: .token(.s4))
          stats(axis: .vertical)
        }
        VStack(alignment: .leading, spacing: .token(.s3)) {
          temperature
          stats(axis: .horizontal)
        }
      }
      if let delta = Format.nowDelta(snapshot.temperatureContext.usualBand?.nowDelta) {
        Text(delta)
          .lexend(.findingPhone)
          .foregroundStyle(Color.token(.ink))
      }
      Text("Rain today \(Format.inches(snapshot.current.rainTodayIn))")
        .lexend(.body)
        .foregroundStyle(Color.token(.inkOnNow))
    }
    .padding(.token(.tilePadPhone))
    .frame(maxWidth: .infinity, alignment: .leading)
    .background(
      Color.token(.nowSurface),
      in: RoundedRectangle(cornerRadius: .token(.radiusTilePhone), style: .continuous)
    )
    .navigationDestination(isPresented: $showsZoom) {
      TemperatureZoomView(snapshot: snapshot)
    }
    #if DEBUG
      .task {
        // Pushed once the tile is on screen, as a tap would.
        if NowTile.opensZoomAtLaunch {
          NowTile.opensZoomAtLaunch = false
          showsZoom = true
        }
      }
    #endif
  }

  /// The temperature, which pushes the temperature zoom.
  private var temperature: some View {
    Button {
      showsZoom = true
    } label: {
      Text(Format.degrees(snapshot.current.temperatureF))
        .lexend(.displayPhone, relativeTo: .largeTitle)
        .foregroundStyle(Color.token(.ink))
        .lineLimit(1)
    }
    .buttonStyle(.plain)
    .accessibilityLabel("Temperature \(Format.degrees(snapshot.current.temperatureF))")
    .accessibilityHint("Shows the temperature zoom")
  }

  #if DEBUG
    /// Read once, so the zoom opens at launch and not again on a later tile.
    @MainActor private static var opensZoomAtLaunch = UserDefaults.standard.bool(
      forKey: "LookoutTemperatureZoom")
  #endif

  @ViewBuilder
  private func stats(axis: Axis) -> some View {
    let layout =
      axis == .vertical
      ? AnyLayout(VStackLayout(alignment: .leading, spacing: .token(.s2)))
      : AnyLayout(HStackLayout(alignment: .top, spacing: .token(.s4)))
    layout {
      stat(Format.degrees(today?.high), label: "high today")
      stat(Format.degrees(today?.low), label: "low today")
    }
  }

  private func stat(_ value: String, label: String) -> some View {
    VStack(alignment: .leading, spacing: 0) {
      Text(value)
        .lexend(.statPhone)
        .foregroundStyle(Color.token(.ink))
      Text(label)
        .lexend(.label, relativeTo: .caption)
        .foregroundStyle(Color.token(.inkOnNow))
    }
    .accessibilityElement(children: .combine)
  }
}
