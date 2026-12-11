import SwiftUI

/// The now tile, the Overview's hero: the current reading on the now surface.
/// It draws what the snapshot says and decides nothing.
struct NowTile: View {
  let snapshot: DashboardSnapshot

  /// Whether the temperature zoom is pushed. A DEBUG build opens it at launch with
  /// `-LookoutTemperatureZoom YES`, so the simulator can reach it without a tap.
  @State private var showsZoom = false
  @Environment(\.dynamicTypeSize) private var typeSize

  private var today: TemperaturePeriod? { snapshot.temperatureContext.today }

  var body: some View {
    VStack(alignment: .leading, spacing: .token(.s3)) {
      // At accessibility sizes the stats move under the hero. One layout that changes axis, not
      // two views, so each number stays the same element as it grows (Dynamic Type, VoiceOver).
      let stacked = typeSize.isAccessibilitySize
      let layout =
        stacked
        ? AnyLayout(VStackLayout(alignment: .leading, spacing: .token(.s3)))
        : AnyLayout(HStackLayout(alignment: .top))
      layout {
        temperature
        if !stacked { Spacer(minLength: .token(.s4)) }
        stats(axis: stacked ? .horizontal : .vertical)
      }
      if let delta = Format.nowDelta(snapshot.temperatureContext.usualBand?.nowDelta) {
        Text(delta)
          .lexend(.findingPhone)
          .foregroundStyle(Color.token(.ink))
          .accessibilityLabel(
            Format.spokenNowDelta(snapshot.temperatureContext.usualBand?.nowDelta) ?? delta)
      }
      Text("Rain today \(Format.inches(snapshot.current.rainTodayIn))")
        .lexend(.body)
        .foregroundStyle(Color.token(.inkOnNow))
        .accessibilityLabel("Rain today \(Format.spokenInches(snapshot.current.rainTodayIn))")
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
        // The hero shrinks to fit a narrow screen at the largest text sizes, never truncates.
        .minimumScaleFactor(0.5)
    }
    .buttonStyle(.plain)
    .accessibilityLabel("Temperature \(Format.spokenDegrees(snapshot.current.temperatureF))")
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
      stat(today?.high, label: "high today")
      stat(today?.low, label: "low today")
    }
  }

  private func stat(_ degrees: Double?, label: String) -> some View {
    VStack(alignment: .leading, spacing: 0) {
      Text(Format.degrees(degrees))
        .lexend(.statPhone)
        .foregroundStyle(Color.token(.ink))
      Text(label)
        .lexend(.label, relativeTo: .caption)
        .foregroundStyle(Color.token(.inkOnNow))
    }
    .accessibilityElement(children: .ignore)
    .accessibilityLabel("\(label), \(Format.spokenDegrees(degrees))")
  }
}
