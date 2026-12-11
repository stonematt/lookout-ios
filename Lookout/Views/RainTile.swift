import Accessibility
import Charts
import SwiftUI

/// What the rain tile draws, read from the snapshot's `rain_now` and the now story's chart
/// (`rain_now.last_3_hours`). It formats values and chooses none (ADR-0002).
struct RainTileContent: Equatable {
  /// One 5-minute slot of the now story's chart.
  struct Slot: Equatable {
    let start: Date
    let end: Date
    /// The rain in the slot; nil when the slot has no reading.
    let rainIn: Double?
    /// The event's running total at the slot's end; nil where Lookout has none.
    let totalIn: Double?
    /// The run of the event-total line this slot belongs to: a slot with no total starts a new
    /// run, so the line never bridges what is missing.
    let run: Int

    /// Where the event-total line passes through the slot, as the board draws it.
    var middle: Date { start.addingTimeInterval(end.timeIntervalSince(start) / 2) }
  }

  /// `Raining` while Lookout says it is raining, else `Rain`.
  let kicker: String
  /// The current event's rain, or missing outside the now story.
  let eventTotal: String
  /// The event total as VoiceOver says it: `0.24 inches`.
  let spokenEventTotal: String
  /// `rain stopped` for an event in the now story that is no longer raining; `last rain` while
  /// it rains and outside the story.
  let lastRainLabel: String
  let lastRain: String
  /// The now story's slots, oldest first; nil outside the story, when the tile draws no chart.
  let slots: [Slot]?
  /// The station's time zone; nil when the snapshot names one the device does not know.
  let timeZone: TimeZone?
  /// The chart's legend, the board's words with the snapshot's slot length: the bars, then the
  /// line. Nil outside the story.
  let legend: [String]?
  /// What the chart shows, for VoiceOver; nil outside the story.
  let chartDescription: String?

  init(snapshot: DashboardSnapshot) {
    let rain = snapshot.rainNow
    let timeZone = TimeZone(identifier: snapshot.station.tz)
    self.timeZone = timeZone
    kicker = rain.raining ? "Raining" : "Rain"
    eventTotal = Format.inches(rain.eventTotalIn)
    spokenEventTotal = Format.spokenInches(rain.eventTotalIn)
    lastRainLabel = !rain.raining && rain.eventStartMs != nil ? "rain stopped" : "last rain"
    lastRain =
      timeZone.map {
        Format.stationTime(rain.lastRainMs, in: $0, builtAtMs: snapshot.builtAtMs)
      } ?? Format.missing
    slots = rain.last3Hours.map(Self.slots)
    legend = rain.last3Hours.map { ["rain each \($0.slotMinutes) min", "event total"] }
    chartDescription = rain.last3Hours.map { story in
      let hours = story.rainIn.count * story.slotMinutes / 60
      return "Rain each \(story.slotMinutes) minutes and the event total, last \(hours) hours"
    }
  }

  /// The slots with rain to draw as bars: a slot with no reading draws none.
  var bars: [Slot] { (slots ?? []).filter { ($0.rainIn ?? 0) > 0 } }

  /// The slots the event-total line passes through.
  var line: [Slot] { (slots ?? []).filter { $0.totalIn != nil } }

  /// The now dot: the last slot's total, where the line ends; nil when that total is missing.
  var now: Slot? { slots?.last.flatMap { $0.totalIn == nil ? nil : $0 } }

  /// The last rain as VoiceOver says it: the time, or `missing` for the screen's dash.
  var spokenLastRain: String { lastRain == Format.missing ? Format.spokenMissing : lastRain }

  /// The chart as an audio graph for VoiceOver: each slot's rain and the event total, in inches,
  /// by station time. The marks are drawn on the board's display scales, so VoiceOver takes its
  /// values from here, not from the marks. Nil outside the story.
  func chartDescriptor() -> AXChartDescriptor? {
    guard let slots, let first = slots.first, let last = slots.last, let legend,
      legend.count == 2
    else { return nil }
    let values = slots.flatMap { [$0.rainIn, $0.totalIn] }.compactMap { $0 }
    let time = AXNumericDataAxisDescriptor(
      title: "Time",
      range: first.start.timeIntervalSince1970...last.end.timeIntervalSince1970,
      gridlinePositions: []
    ) { [timeZone] seconds in
      timeZone.map { Format.clock(Date(timeIntervalSince1970: seconds), in: $0) }
        ?? Format.spokenMissing
    }
    let rain = AXNumericDataAxisDescriptor(
      title: "Rain", range: 0...max(values.max() ?? 0, 0.01), gridlinePositions: []
    ) { Format.spokenInches($0) }
    let bars = AXDataSeriesDescriptor(
      name: legend[0], isContinuous: false,
      dataPoints: slots.compactMap { slot in
        slot.rainIn.map { AXDataPoint(x: slot.start.timeIntervalSince1970, y: $0) }
      })
    let line = AXDataSeriesDescriptor(
      name: legend[1], isContinuous: true,
      dataPoints: slots.compactMap { slot in
        slot.totalIn.map { AXDataPoint(x: slot.middle.timeIntervalSince1970, y: $0) }
      })
    return AXChartDescriptor(
      title: chartDescription, summary: "\(spokenEventTotal) event total", xAxis: time,
      yAxis: rain, additionalAxes: [], series: [bars, line])
  }

  /// The time under the chart's axis, in station time; nil without a known time zone.
  func clock(_ date: Date) -> String? {
    timeZone.map { Format.clock(date, in: $0) }
  }

  private static func slots(_ story: RainSlots) -> [Slot] {
    let length = TimeInterval(story.slotMinutes * 60)
    let start = Date(snapshotMs: story.startMs)
    var run = 0
    return story.rainIn.indices.map { index in
      let totalIn = index < story.totalIn.count ? story.totalIn[index] : nil
      if totalIn == nil { run += 1 }
      let slotStart = start.addingTimeInterval(length * Double(index))
      return Slot(
        start: slotStart, end: slotStart.addingTimeInterval(length),
        rainIn: story.rainIn[index], totalIn: totalIn, run: run)
    }
  }
}

/// The rain tile on the Overview: the event total, when rain stopped, and the now story's last
/// 3 hours: rain each 5 minutes as bars and the event total as a line ending in the now dot. It
/// draws what the snapshot says and decides nothing.
struct RainTile: View {
  private let content: RainTileContent
  /// The chart grows with the text so its axis labels keep their room at large sizes.
  @ScaledMetric(relativeTo: .caption) private var chartHeight: CGFloat = 110
  @Environment(\.dynamicTypeSize) private var typeSize

  init(snapshot: DashboardSnapshot) {
    content = RainTileContent(snapshot: snapshot)
  }

  var body: some View {
    VStack(alignment: .leading, spacing: .token(.s3)) {
      Text(content.kicker)
        .lexend(.kicker, relativeTo: .subheadline)
        .foregroundStyle(Color.token(.ink2))
      // Side by side, or stacked at accessibility sizes: one layout that changes axis, so each
      // number stays the same element as it grows.
      (typeSize.isAccessibilitySize
        ? AnyLayout(VStackLayout(alignment: .leading, spacing: .token(.s3)))
        : AnyLayout(HStackLayout(alignment: .top, spacing: .token(.s4)))) { stats }
      if let slots = content.slots, let first = slots.first, let last = slots.last {
        VStack(alignment: .leading, spacing: .token(.s1)) {
          chart(from: first.start, to: last.end)
          legend
        }
      }
    }
    .padding(.token(.tilePadPhone))
    .frame(maxWidth: .infinity, alignment: .leading)
    .background(
      Color.token(.tile),
      in: RoundedRectangle(cornerRadius: .token(.radiusTilePhone), style: .continuous))
  }

  /// The event total and last rain, side by side or stacked.
  @ViewBuilder
  private var stats: some View {
    stat(content.eventTotal, spoken: content.spokenEventTotal, label: "event total")
    stat(content.lastRain, spoken: content.spokenLastRain, label: content.lastRainLabel)
  }

  /// One number with its label under it.
  private func stat(_ value: String, spoken: String, label: String) -> some View {
    VStack(alignment: .leading, spacing: 0) {
      Text(value)
        .lexend(.statPhone)
        .foregroundStyle(Color.token(.ink))
      Text(label)
        .lexend(.label, relativeTo: .caption)
        .foregroundStyle(Color.token(.ink3))
    }
    .accessibilityElement(children: .ignore)
    .accessibilityLabel("\(label), \(spoken)")
  }

  // The board's display scaling (`storyChart` on the prototype board), placement only and no
  // data decision: the bars and the line keep their own scales, the tallest bar reaching the grid
  // line and the event total the line's top. The floors keep a trace of rain from filling the
  // chart.
  /// The grid line's height, the tallest bar's, as a fraction of the event total's top.
  private static let barTop = 0.77
  /// The least rain the bars' scale spans, in inches.
  private static let barFloorIn = 0.02
  /// The least event total the line's scale spans, in inches.
  private static let totalFloorIn = 0.05
  /// The chart's height above the event total's top, room for the now label.
  private static let headroom = 1.3
  /// The board's 1-pixel gap between bars, as time: 30 seconds of a 5-minute slot.
  private static let barGap: TimeInterval = 30
  /// The board's stroke and mark sizes.
  private static let lineWidth: CGFloat = 3.5
  private static let nowRingSize: CGFloat = 180
  private static let nowDotSize: CGFloat = 90
  /// The most the chart grows to with the text.
  private static let chartMaxHeight: CGFloat = 170

  private func chart(from start: Date, to end: Date) -> some View {
    let barScale = max(Self.barFloorIn, content.bars.compactMap(\.rainIn).max() ?? 0)
    let totalScale = max(Self.totalFloorIn, content.line.compactMap(\.totalIn).max() ?? 0)
    let middle = start.addingTimeInterval(end.timeIntervalSince(start) / 2)
    return Chart {
      RuleMark(y: .value("Grid", Self.barTop))
        .foregroundStyle(Color.token(.rule))
        .lineStyle(StrokeStyle(lineWidth: 1))
      RuleMark(y: .value("Base", 0))
        .foregroundStyle(Color.token(.ruleStrong))
        .lineStyle(StrokeStyle(lineWidth: 1))
      bars(scale: barScale)
      line(scale: totalScale)
    }
    .chartXScale(domain: start...end)
    // Headroom above the event total, which ends at its highest, for the now label.
    .chartYScale(domain: 0...Self.headroom)
    .chartYAxis(.hidden)
    .chartXAxis {
      AxisMarks(values: [start, middle, end]) { value in
        AxisValueLabel(anchor: anchor(for: value.index)) {
          Text(axisLabel(value.index, value.as(Date.self)))
        }
        .foregroundStyle(Color.token(.ink3))
      }
    }
    .frame(height: min(chartHeight, Self.chartMaxHeight))
    // Past this size the axis labels collide; the stats above carry the same values in full size.
    .dynamicTypeSize(...DynamicTypeSize.accessibility1)
    // One element for the whole chart, with an audio graph of its values (`chartDescriptor`).
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(content.chartDescription ?? "")
    .accessibilityValue("\(content.spokenEventTotal) event total")
    .accessibilityChartDescriptor(RainChartDescriptor(content: content))
  }

  /// Rain each 5 minutes: a bar for each slot that rained, none for a slot with no reading.
  @ChartContentBuilder
  private func bars(scale barScale: Double) -> some ChartContent {
    ForEach(content.bars, id: \.start) { slot in
      let height: Double = (slot.rainIn ?? 0) / barScale * Self.barTop
      let end: Date = slot.end.addingTimeInterval(-Self.barGap)
      RectangleMark(
        xStart: .value("Start", slot.start),
        xEnd: .value("End", end),
        yStart: .value("Base", 0.0),
        yEnd: .value("Rain each 5 min", height)
      )
      .foregroundStyle(Color.token(.rainBar))
    }
  }

  /// The event-total line, ending in the now dot with its label.
  @ChartContentBuilder
  private func line(scale totalScale: Double) -> some ChartContent {
    ForEach(content.line, id: \.start) { slot in
      LineMark(
        x: .value("Time", slot.middle),
        y: .value("Event total", (slot.totalIn ?? 0) / totalScale),
        series: .value("Run", slot.run)
      )
      .foregroundStyle(Color.token(.rainLine))
      .lineStyle(StrokeStyle(lineWidth: Self.lineWidth, lineCap: .round, lineJoin: .round))
    }
    if let now = content.now, let total = now.totalIn {
      // The tile-coloured ring the board draws around the now dot.
      PointMark(x: .value("Time", now.middle), y: .value("Event total", total / totalScale))
        .symbolSize(Self.nowRingSize)
        .foregroundStyle(Color.token(.tile))
      PointMark(x: .value("Time", now.middle), y: .value("Event total", total / totalScale))
        .symbolSize(Self.nowDotSize)
        .foregroundStyle(Color.token(.now))
        .annotation(position: .topLeading, spacing: 0) {
          Text(Format.inches(total))
            .lexend(.annotation, relativeTo: .caption)
            .foregroundStyle(Color.token(.now))
        }
    }
  }

  /// The x axis's three marks, in the order the chart gives them.
  private enum AxisMark: Int {
    case start, middle, end
  }

  /// The board's axis: the start and middle of the story by the clock, then `now`.
  private func axisLabel(_ index: Int, _ date: Date?) -> String {
    if AxisMark(rawValue: index) == .end { return "now" }
    return date.flatMap(content.clock) ?? Format.missing
  }

  /// Each axis label sits inside the chart: the first from its left edge, the last from its right.
  private func anchor(for index: Int) -> UnitPoint {
    switch AxisMark(rawValue: index) {
    case .start: .topLeading
    case .end: .topTrailing
    default: .top
    }
  }

  /// The legend under the chart; its items stack when they do not fit side by side.
  private var legend: some View {
    ViewThatFits(in: .horizontal) {
      HStack(spacing: .token(.s4)) { legendItems }
      VStack(alignment: .leading, spacing: .token(.s1)) { legendItems }
    }
    .accessibilityHidden(true)
  }

  /// The board's legend swatches: a bar square and a line stroke.
  @ViewBuilder
  private var legendItems: some View {
    let labels = content.legend ?? []
    if labels.count == 2 {
      legendItem(labels[0]) {
        RoundedRectangle(cornerRadius: 1).fill(Color.token(.rainBar)).frame(width: 10, height: 10)
      }
      legendItem(labels[1]) {
        Capsule().fill(Color.token(.rainLine)).frame(width: 14, height: Self.lineWidth)
      }
    }
  }

  /// One legend item: its swatch, then its label.
  private func legendItem(_ label: String, @ViewBuilder swatch: () -> some View) -> some View {
    HStack(spacing: .token(.s2)) {
      swatch()
      Text(label)
        .lexend(.label, relativeTo: .caption)
        .foregroundStyle(Color.token(.ink3))
    }
  }
}

/// Hands the rain tile's audio graph to SwiftUI.
private struct RainChartDescriptor: AXChartDescriptorRepresentable {
  let content: RainTileContent

  func makeChartDescriptor() -> AXChartDescriptor {
    content.chartDescriptor()
      ?? AXChartDescriptor(
        title: nil, summary: nil,
        xAxis: AXNumericDataAxisDescriptor(
          title: "Time", range: 0...1, gridlinePositions: [], valueDescriptionProvider: { _ in "" }),
        yAxis: nil, additionalAxes: [], series: [])
  }
}
