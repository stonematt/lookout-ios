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
  /// `rain stopped` for an event in the now story that is no longer raining; `last rain` while
  /// it rains and outside the story.
  let lastRainLabel: String
  let lastRain: String
  /// The now story's slots, oldest first; nil outside the story, when the tile draws no chart.
  let slots: [Slot]?
  /// The station's time zone; nil when the snapshot names one the device does not know.
  let timeZone: TimeZone?
  /// The chart's legend, as the board reads it: the bars, then the line.
  static let legend = ["rain each 5 min", "event total"]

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
    slots = rain.last3Hours.map(Self.slots)
  }

  /// The slots with rain to draw as bars: a slot with no reading draws none.
  var bars: [Slot] { (slots ?? []).filter { ($0.rainIn ?? 0) > 0 } }

  /// The slots the event-total line passes through.
  var line: [Slot] { (slots ?? []).filter { $0.totalIn != nil } }

  /// The now dot: the last slot's total, where the line ends; nil when that total is missing.
  var now: Slot? { slots?.last.flatMap { $0.totalIn == nil ? nil : $0 } }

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

  // The bars and the line keep their own scales, as on the board: the tallest bar reaches the
  // grid line, the event total the line's top. The floors keep a trace of rain from filling the chart.
  private static let barTop = 0.77
  private static let barFloorIn = 0.02
  private static let totalFloorIn = 0.05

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
    .chartYScale(domain: 0...1.3)
    .chartYAxis(.hidden)
    .chartXAxis {
      AxisMarks(values: [start, middle, end]) { value in
        AxisValueLabel(anchor: anchor(for: value.index)) {
          Text(axisLabel(value.index, value.as(Date.self)))
        }
        .foregroundStyle(Color.token(.ink3))
      }
    }
    .frame(height: min(chartHeight, 170))
    // Past this size the axis labels collide; the stats above carry the same values in full size.
    .dynamicTypeSize(...DynamicTypeSize.accessibility1)
    .accessibilityElement(children: .ignore)
    .accessibilityLabel("Rain each 5 minutes and the event total, last 3 hours")
    .accessibilityValue("\(content.eventTotal) event total")
  }

  /// Rain each 5 minutes: a bar for each slot that rained, none for a slot with no reading.
  @ChartContentBuilder
  private func bars(scale barScale: Double) -> some ChartContent {
    ForEach(content.bars, id: \.start) { slot in
      let height: Double = (slot.rainIn ?? 0) / barScale * Self.barTop
      let end: Date = slot.end.addingTimeInterval(-30)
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
      .lineStyle(StrokeStyle(lineWidth: 3.5, lineCap: .round, lineJoin: .round))
    }
    if let now = content.now, let total = now.totalIn {
      // The tile-coloured ring the board draws around the now dot.
      PointMark(x: .value("Time", now.middle), y: .value("Event total", total / totalScale))
        .symbolSize(180)
        .foregroundStyle(Color.token(.tile))
      PointMark(x: .value("Time", now.middle), y: .value("Event total", total / totalScale))
        .symbolSize(90)
        .foregroundStyle(Color.token(.now))
        .annotation(position: .topLeading, spacing: 0) {
          Text(Format.inches(total))
            .lexend(.annotation, relativeTo: .caption)
            .foregroundStyle(Color.token(.now))
        }
    }
  }

  /// The board's axis: the start and middle of the 3 hours by the clock, then `now`.
  private func axisLabel(_ index: Int, _ date: Date?) -> String {
    if index == 2 { return "now" }
    return date.flatMap(content.clock) ?? Format.missing
  }

  private func anchor(for index: Int) -> UnitPoint {
    switch index {
    case 0: .topLeading
    case 2: .topTrailing
    default: .top
    }
  }

  private var legend: some View {
    ViewThatFits(in: .horizontal) {
      HStack(spacing: .token(.s4)) { legendItems }
      VStack(alignment: .leading, spacing: .token(.s1)) { legendItems }
    }
    .accessibilityHidden(true)
  }

  @ViewBuilder
  private var legendItems: some View {
    legendItem(RainTileContent.legend[0]) {
      RoundedRectangle(cornerRadius: 1).fill(Color.token(.rainBar)).frame(width: 10, height: 10)
    }
    legendItem(RainTileContent.legend[1]) {
      Capsule().fill(Color.token(.rainLine)).frame(width: 14, height: 3)
    }
  }

  private func legendItem(_ label: String, @ViewBuilder swatch: () -> some View) -> some View {
    HStack(spacing: .token(.s2)) {
      swatch()
      Text(label)
        .lexend(.label, relativeTo: .caption)
        .foregroundStyle(Color.token(.ink3))
    }
  }
}
