import Charts
import SwiftUI

/// What the rain tile draws, read from the snapshot's `rain_now` and the open event's curve
/// (`rain_events.open_curve`). It formats values and chooses none (ADR-0002).
struct RainTileContent: Equatable {
  /// One reading of the open event's curve.
  struct CurvePoint: Equatable {
    let date: Date
    /// The event rain so far at this reading.
    let inches: Double
    /// The run of readings this one belongs to: a gap over 10 minutes, or a reading with no
    /// value, starts a new run, so the line never bridges what is missing.
    let segment: Int
  }

  /// `Raining` while Lookout says it is raining, else `Rain`.
  let kicker: String
  /// The current event's rain, or missing outside the now story.
  let eventTotal: String
  /// `rain stopped` for an event in the now story that is no longer raining; `last rain` while
  /// it rains and outside the story.
  let lastRainLabel: String
  let lastRain: String
  /// The open event's accumulation, oldest first; nil when no event is open. The last point is
  /// the now dot.
  let curve: [CurvePoint]?
  /// The station's time zone; nil when the snapshot names one the device does not know.
  let timeZone: TimeZone?

  init(snapshot: DashboardSnapshot) {
    let rain = snapshot.rainNow
    let timeZone = TimeZone(identifier: snapshot.station.tz)
    self.timeZone = timeZone
    kicker = rain.raining ? "Raining" : "Rain"
    eventTotal = Format.inches(rain.eventTotalIn)
    lastRainLabel = !rain.raining && rain.eventStartMs != nil ? "rain stopped" : "last rain"
    lastRain =
      timeZone.map {
        Format.stationTime(rain.lastRainMs, in: $0, builtAtMs: snapshot.builtAtMs)
      } ?? Format.missing
    curve = snapshot.rainEvents.openCurve.map(Self.points)
  }

  /// A date's station-local hour, 0 to 23, for the curve's axis labels; nil without a known
  /// time zone.
  func stationHour(_ date: Date) -> Int? {
    timeZone.map { Calendar.station($0).component(.hour, from: date) }
  }

  private static func points(_ curve: EventCurve) -> [CurvePoint] {
    var segment = 0
    var points: [CurvePoint] = []
    for index in curve.tMs.indices {
      if index < curve.gapMinutes.count, curve.gapMinutes[index] != nil { segment += 1 }
      guard index < curve.eventIn.count, let inches = curve.eventIn[index] else {
        segment += 1
        continue
      }
      points.append(
        CurvePoint(date: Date(snapshotMs: curve.tMs[index]), inches: inches, segment: segment))
    }
    return points
  }
}

/// The rain tile on the Overview: the event total, when rain stopped, and the open event's
/// accumulation curve ending in the now dot. It draws what the snapshot says and decides nothing.
struct RainTile: View {
  private let content: RainTileContent
  /// The chart grows with the text so its axis labels keep their room at large sizes.
  @ScaledMetric(relativeTo: .caption) private var chartHeight: CGFloat = 120

  init(snapshot: DashboardSnapshot) {
    content = RainTileContent(snapshot: snapshot)
  }

  var body: some View {
    VStack(alignment: .leading, spacing: .token(.s3)) {
      Text(content.kicker)
        .lexend(.kicker, relativeTo: .subheadline)
        .foregroundStyle(Color.token(.ink2))
      ViewThatFits(in: .horizontal) {
        HStack(alignment: .top, spacing: .token(.s4)) { stats }
        VStack(alignment: .leading, spacing: .token(.s3)) { stats }
      }
      if let curve = content.curve, !curve.isEmpty {
        chart(curve)
      }
    }
    .padding(.token(.tilePadPhone))
    .frame(maxWidth: .infinity, alignment: .leading)
    .background(
      Color.token(.tile),
      in: RoundedRectangle(cornerRadius: .token(.radiusTilePhone), style: .continuous))
  }

  @ViewBuilder
  private var stats: some View {
    stat(content.eventTotal, label: "event total")
    stat(content.lastRain, label: content.lastRainLabel)
  }

  private func stat(_ value: String, label: String) -> some View {
    VStack(alignment: .leading, spacing: 0) {
      Text(value)
        .lexend(.statPhone)
        .foregroundStyle(Color.token(.ink))
      Text(label)
        .lexend(.label, relativeTo: .caption)
        .foregroundStyle(Color.token(.ink3))
    }
    .accessibilityElement(children: .combine)
  }

  private func chart(_ curve: [RainTileContent.CurvePoint]) -> some View {
    Chart {
      ForEach(Array(curve.enumerated()), id: \.offset) { _, point in
        LineMark(
          x: .value("Time", point.date),
          y: .value("Event rain", point.inches),
          series: .value("Run", point.segment)
        )
        .foregroundStyle(Color.token(.rainLine))
        .lineStyle(StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round))
      }
      if let now = curve.last {
        // The tile-coloured ring the board draws around the now dot.
        PointMark(x: .value("Time", now.date), y: .value("Event rain", now.inches))
          .symbolSize(180)
          .foregroundStyle(Color.token(.tile))
        PointMark(x: .value("Time", now.date), y: .value("Event rain", now.inches))
          .symbolSize(90)
          .foregroundStyle(Color.token(.now))
      }
    }
    .chartXAxis {
      AxisMarks(values: .automatic(desiredCount: 3)) { value in
        AxisGridLine().foregroundStyle(Color.token(.rule))
        AxisValueLabel {
          if let date = value.as(Date.self), let hour = content.stationHour(date) {
            Text(Format.hour(hour))
          }
        }
        .foregroundStyle(Color.token(.ink3))
      }
    }
    .chartYAxis {
      AxisMarks(position: .trailing, values: .automatic(desiredCount: 3)) { value in
        AxisGridLine().foregroundStyle(Color.token(.rule))
        AxisValueLabel {
          if let inches = value.as(Double.self) {
            Text(Format.inchesNumber(inches))
          }
        }
        .foregroundStyle(Color.token(.ink3))
      }
    }
    .environment(\.timeZone, content.timeZone ?? .gmt)
    .frame(height: min(chartHeight, 180))
    // Past this size the axis labels collide; the stats above carry the same values in full size.
    .dynamicTypeSize(...DynamicTypeSize.accessibility1)
    .accessibilityElement(children: .ignore)
    .accessibilityLabel("Event rain over time, \(content.eventTotal) so far")
  }
}
