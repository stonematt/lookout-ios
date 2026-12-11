import Accessibility
import Charts
import SwiftUI

/// The temperature zoom, pushed from the now tile: today against the usual band, the windows and
/// the whole record, and now. It draws `TemperatureZoom`, the snapshot's values, and decides
/// nothing.
struct TemperatureZoomView: View {
  let snapshot: DashboardSnapshot

  var body: some View {
    ScrollView {
      TemperatureZoomBody(snapshot: snapshot)
    }
    .background(Color.token(.ground))
    .navigationTitle("Temperature")
    // A pushed detail screen takes the small inline title; the back button carries the Overview's.
    .navigationBarTitleDisplayMode(.inline)
  }
}

/// The zoom's content, apart from its scroll view, so a test can draw it whole.
struct TemperatureZoomBody: View {
  let snapshot: DashboardSnapshot

  var body: some View {
    let zoom = TemperatureZoom(snapshot)
    VStack(alignment: .leading, spacing: 0) {
      VStack(alignment: .leading, spacing: .token(.s3)) {
        Text(Format.degrees(snapshot.current.temperatureF))
          .lexend(.displayPhone, relativeTo: .largeTitle)
          .foregroundStyle(Color.token(.ink))
          .lineLimit(1)
          .minimumScaleFactor(0.5)
          .accessibilityLabel(
            "Temperature \(Format.spokenDegrees(snapshot.current.temperatureF))")
        if let delta = Format.nowDelta(snapshot.temperatureContext.usualBand?.nowDelta) {
          Text(delta)
            .lexend(.findingPhone)
            .foregroundStyle(Color.token(.ink2))
            .accessibilityLabel(
              Format.spokenNowDelta(snapshot.temperatureContext.usualBand?.nowDelta) ?? delta)
        }
      }
      .padding(.bottom, .token(.s4))

      ZoomPanel(title: "Today against the usual band") {
        TodayChart(zoom: zoom)
        Legend {
          Swatch(color: .token(.tempBand), edge: .token(.tempBandEdge))
        } label: {
          Text(zoom.bandLabel)
        }
      }

      ZoomPanel(title: "The windows, and the whole record") {
        VStack(alignment: .leading, spacing: 0) {
          Text(zoom.position ?? Format.missing)
            .lexend(.statPhone)
            .foregroundStyle(Color.token(.ink))
          Text("now against the record's middle half")
            .lexend(.label, relativeTo: .caption)
            .foregroundStyle(Color.token(.ink3))
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(
          "\(zoom.position ?? Format.spokenMissing), now against the record's middle half")
        WindowsChart(zoom: zoom)
        Legend {
          Swatch(color: .token(.tempIqr))
        } label: {
          Text("middle half · line: low to high")
        }
        WindowValues(rows: zoom.rows)
      }
    }
    .padding(.horizontal, .token(.gutter))
    .padding(.vertical, .token(.s4))
    .frame(maxWidth: .infinity, alignment: .leading)
  }
}

/// One titled panel of the zoom, under a rule.
private struct ZoomPanel<Content: View>: View {
  let title: String
  @ViewBuilder let content: Content

  var body: some View {
    VStack(alignment: .leading, spacing: .token(.s3)) {
      Text(title)
        .lexend(.kicker, relativeTo: .subheadline)
        .foregroundStyle(Color.token(.ink3))
        .accessibilityAddTraits(.isHeader)
      content
    }
    .padding(.vertical, .token(.s4))
    .overlay(alignment: .top) {
      Rectangle().fill(Color.token(.ruleStrong)).frame(height: 0.5)
    }
  }
}

/// A chart legend: a key mark and its words.
private struct Legend<Key: View, Label: View>: View {
  @ViewBuilder let key: Key
  @ViewBuilder let label: Label

  var body: some View {
    HStack(alignment: .firstTextBaseline, spacing: .token(.s2)) {
      key
      label
        .lexend(.label, relativeTo: .caption)
        .foregroundStyle(Color.token(.ink3))
    }
  }
}

/// A legend's colour key.
private struct Swatch: View {
  let color: Color
  var edge: Color? = nil

  var body: some View {
    RoundedRectangle(cornerRadius: 2).fill(color)
      .overlay {
        if let edge { RoundedRectangle(cornerRadius: 2).strokeBorder(edge, lineWidth: 1) }
      }
      .frame(width: 14, height: 10)
  }
}

/// Today's line against the usual band and its median, by station-local hour, ending at now.
private struct TodayChart: View {
  let zoom: TemperatureZoom
  @ScaledMetric(relativeTo: .body) private var height: CGFloat = 220

  var body: some View {
    Chart {
      if zoom.bandHasMiddleHalf {
        ForEach(zoom.band) { hour in
          if let q1 = hour.q1, let q3 = hour.q3 {
            AreaMark(
              x: .value("Hour", hour.x), yStart: .value("Usual low", q1),
              yEnd: .value("Usual high", q3)
            )
            .foregroundStyle(Color.token(.tempBand))
          }
        }
        // The band's edges keep it at 3:1 on the ground in light, where its fill is pale.
        ForEach(zoom.band) { hour in
          if let q1 = hour.q1 {
            LineMark(
              x: .value("Hour", hour.x), y: .value("Usual low", q1),
              series: .value("Line", "usual low edge")
            )
            .foregroundStyle(Color.token(.tempBandEdge))
            .lineStyle(StrokeStyle(lineWidth: 1))
          }
          if let q3 = hour.q3 {
            LineMark(
              x: .value("Hour", hour.x), y: .value("Usual high", q3),
              series: .value("Line", "usual high edge")
            )
            .foregroundStyle(Color.token(.tempBandEdge))
            .lineStyle(StrokeStyle(lineWidth: 1))
          }
        }
      }
      ForEach(zoom.band) { hour in
        if let median = hour.median {
          LineMark(
            x: .value("Hour", hour.x), y: .value("Usual median", median),
            series: .value("Line", "median")
          )
          .foregroundStyle(medianColor)
          .lineStyle(StrokeStyle(lineWidth: 1.5, dash: [4, 3]))
        }
      }
      ForEach(zoom.today) { point in
        LineMark(
          x: .value("Hour", point.x), y: .value("Temperature", point.temperature),
          series: .value("Line", "today \(point.segment)")
        )
        .foregroundStyle(Color.token(.ink))
        .lineStyle(StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round))
      }
      if let hour = zoom.nowHour, let now = zoom.now {
        PointMark(x: .value("Hour", hour), y: .value("Now", now))
          .foregroundStyle(Color.token(.now))
          .symbolSize(90)
          .annotation(position: .topLeading, spacing: 2) {
            Text("now \(Format.degrees(now))")
              .lexend(.annotation, relativeTo: .caption)
              .foregroundStyle(Color.token(.now))
          }
      }
    }
    .chartXScale(domain: 0...24)
    .chartYScale(domain: .automatic(includesZero: false))
    .chartXAxis {
      AxisMarks(values: [0, 6, 12, 18]) { value in
        AxisGridLine()
        AxisValueLabel {
          if let hour = value.as(Int.self) { Text(Format.hour(hour)) }
        }
      }
    }
    .chartYAxis {
      AxisMarks(position: .leading) { value in
        AxisGridLine()
        AxisValueLabel {
          if let degrees = value.as(Double.self) { Text(Format.degrees(degrees)) }
        }
      }
    }
    .frame(height: height)
    // Past this size the four hour labels collide; the hero and the values list carry the numbers
    // in full size, and VoiceOver reads the chart's values from its audio graph.
    .dynamicTypeSize(...DynamicTypeSize.accessibility1)
    .accessibilityElement(children: .ignore)
    .accessibilityLabel("Today against the usual band")
    .accessibilityValue(zoom.now.map { "now \(Format.spokenDegrees($0))" } ?? "")
    .accessibilityChartDescriptor(AudioGraph(descriptor: zoom.todayChartDescriptor()))
  }

  /// The median draws in the median token over the band. Without a middle half it has no band
  /// under it, so it takes ink-2 to stay visible on the ground.
  private var medianColor: Color {
    zoom.bandHasMiddleHalf ? .token(.median) : .token(.ink2)
  }
}

/// Each window's low to high with its middle half, the usual range and the Full history, one row
/// each on a shared temperature axis, with the now rule down through them. Each row is its own
/// small chart under its name, so a large text size can move the name above the row.
private struct WindowsChart: View {
  let zoom: TemperatureZoom
  @ScaledMetric(relativeTo: .body) private var rowHeight: CGFloat = 32
  @ScaledMetric(relativeTo: .caption) private var nameWidth: CGFloat = 84
  @ScaledMetric(relativeTo: .caption) private var labelHeight: CGFloat = 20
  @Environment(\.dynamicTypeSize) private var typeSize

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      if let now = zoom.now {
        line(name: nil) {
          Chart {
            PointMark(x: .value("Now", now), y: .value("Row", 0))
              .symbolSize(0)
              .annotation(position: .overlay, alignment: .bottomLeading, spacing: 0) {
                Text("now \(Format.degrees(now))")
                  .lexend(.annotation, relativeTo: .caption)
                  .foregroundStyle(Color.token(.now))
                  .fixedSize()
              }
          }
          .rowStyle(domain: zoom.windowsDomain, gridLines: false)
          .frame(height: labelHeight)
        }
      }
      ForEach(zoom.rows) { row in
        line(name: row.name) {
          WindowRow(row: row, now: zoom.now, domain: zoom.windowsDomain)
            .frame(height: rowHeight)
        }
      }
      line(name: nil) {
        Chart {
          RuleMark(x: .value("Low", zoom.windowsDomain.lowerBound)).opacity(0)
        }
        .chartXScale(domain: zoom.windowsDomain)
        .chartYAxis(.hidden)
        .chartXAxis {
          AxisMarks { value in
            AxisValueLabel {
              if let degrees = value.as(Double.self) { Text(Format.degrees(degrees)) }
            }
          }
        }
        .frame(height: labelHeight)
      }
    }
    // The values list below reads the same rows, so VoiceOver reads them there once.
    .accessibilityHidden(true)
  }

  /// One line of the chart: a name beside its row, or above it at accessibility sizes.
  @ViewBuilder
  private func line<Row: View>(name: String?, @ViewBuilder row: () -> Row) -> some View {
    if typeSize.isAccessibilitySize {
      VStack(alignment: .leading, spacing: 0) {
        if let name { nameText(name) }
        row()
      }
    } else {
      HStack(spacing: .token(.s2)) {
        Group {
          if let name { nameText(name) } else { Color.clear }
        }
        .frame(width: nameWidth, alignment: .leading)
        row()
      }
    }
  }

  private func nameText(_ name: String) -> some View {
    Text(name)
      .lexend(.label, relativeTo: .caption)
      .foregroundStyle(Color.token(.ink3))
  }
}

/// One window's marks: low to high as a line with end dots and the middle half as a bar, or for the
/// usual range a band; and the now rule through it.
private struct WindowRow: View {
  let row: TemperatureZoom.Row
  let now: Double?
  let domain: ClosedRange<Double>

  var body: some View {
    Chart {
      if let low = row.low, let high = row.high {
        if row.kind == .window {
          RuleMark(
            xStart: .value("Low", low), xEnd: .value("High", high), y: .value("Row", row.name)
          )
          .foregroundStyle(Color.token(.ink3))
          .lineStyle(StrokeStyle(lineWidth: 1.5))
          PointMark(x: .value("Low", low), y: .value("Row", row.name))
            .foregroundStyle(Color.token(.ink3))
            .symbolSize(28)
          PointMark(x: .value("High", high), y: .value("Row", row.name))
            .foregroundStyle(Color.token(.ink3))
            .symbolSize(28)
          if let q1 = row.q1, let q3 = row.q3 {
            BarMark(
              xStart: .value("Q1", q1), xEnd: .value("Q3", q3), y: .value("Row", row.name),
              height: .fixed(12)
            )
            .foregroundStyle(Color.token(.tempIqr))
            .clipShape(RoundedRectangle(cornerRadius: 3))
          }
        }
      }
      if let now {
        RuleMark(x: .value("Now", now))
          .foregroundStyle(Color.token(.now))
          .lineStyle(StrokeStyle(lineWidth: 2))
      }
    }
    .rowStyle(domain: domain, gridLines: true)
    .chartBackground { proxy in
      // The usual range is a band with an edge, which a bar mark cannot draw, so it sits behind
      // the marks at the chart's own positions for its low and high.
      GeometryReader { geometry in
        if row.kind == .usual, let low = row.low, let high = row.high,
          let plot = proxy.plotFrame,
          let start = proxy.position(forX: low), let end = proxy.position(forX: high)
        {
          let frame = geometry[plot]
          RoundedRectangle(cornerRadius: 4)
            .fill(Color.token(.tempBand))
            .overlay {
              RoundedRectangle(cornerRadius: 4).strokeBorder(
                Color.token(.tempBandEdge), lineWidth: 1)
            }
            .frame(width: end - start, height: 16)
            .position(x: frame.minX + (start + end) / 2, y: frame.midY)
        }
      }
    }
  }
}

extension View {
  /// A row of the windows chart: the shared temperature axis, no axis labels.
  fileprivate func rowStyle(domain: ClosedRange<Double>, gridLines: Bool) -> some View {
    self
      .chartXScale(domain: domain)
      .chartYAxis(.hidden)
      .chartXAxis {
        AxisMarks { _ in
          if gridLines { AxisGridLine() }
        }
      }
  }
}

/// The windows' numbers, low to high, one row each. A missing window reads as missing.
private struct WindowValues: View {
  let rows: [TemperatureZoom.Row]
  @Environment(\.dynamicTypeSize) private var typeSize

  var body: some View {
    // Name and value side by side, or the value under its name at accessibility sizes. One layout
    // that changes axis, so each number stays the same element as it grows.
    let stacked = typeSize.isAccessibilitySize
    let layout =
      stacked
      ? AnyLayout(VStackLayout(alignment: .leading, spacing: 0))
      : AnyLayout(HStackLayout(alignment: .firstTextBaseline))
    VStack(alignment: .leading, spacing: .token(.s2)) {
      ForEach(rows) { row in
        layout {
          name(row)
          if !stacked { Spacer(minLength: .token(.s4)) }
          value(row)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(row.spokenRange)
      }
    }
  }

  private func name(_ row: TemperatureZoom.Row) -> some View {
    Text(row.name)
      .lexend(.body)
      .foregroundStyle(Color.token(.ink2))
  }

  private func value(_ row: TemperatureZoom.Row) -> some View {
    let range =
      row.low == nil && row.high == nil
      ? Format.missing
      : "\(Format.degrees(row.low)) to \(Format.degrees(row.high))"
    return Text(row.prorated ? "≈ \(range)" : range)
      .lexend(.body)
      .foregroundStyle(Color.token(.ink))
  }
}
