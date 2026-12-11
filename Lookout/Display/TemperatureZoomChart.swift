import Accessibility
import Foundation

extension TemperatureZoom {
  /// Today's chart as an audio graph for VoiceOver: today's line, the usual median and the edges
  /// of the usual band, in degrees by station-local time. The chart draws hundreds of marks, so VoiceOver
  /// reads it as one element with this graph rather than a stop for each mark.
  func todayChartDescriptor() -> AXChartDescriptor {
    let values =
      today.map(\.temperature) + band.flatMap { [$0.q1, $0.q3, $0.median] }.compactMap { $0 }
    let hours = AXNumericDataAxisDescriptor(
      title: "Time", range: 0...24, gridlinePositions: [0, 6, 12, 18],
      valueDescriptionProvider: Self.spokenTime)
    let degrees = AXNumericDataAxisDescriptor(
      title: "Temperature", range: (values.min() ?? 0)...(values.max() ?? 100),
      gridlinePositions: [], valueDescriptionProvider: { Format.spokenDegrees($0) })
    let line = { (name: String, points: [AXDataPoint]) in
      AXDataSeriesDescriptor(name: name, isContinuous: true, dataPoints: points)
    }
    var series = [line("today", today.map { AXDataPoint(x: $0.x, y: $0.temperature) })]
    series.append(
      line("usual median", band.compactMap { h in h.median.map { AXDataPoint(x: h.x, y: $0) } }))
    if bandHasMiddleHalf {
      series.append(
        line(
          "usual band, lower edge", band.compactMap { h in h.q1.map { AXDataPoint(x: h.x, y: $0) } }
        ))
      series.append(
        line(
          "usual band, upper edge", band.compactMap { h in h.q3.map { AXDataPoint(x: h.x, y: $0) } }
        ))
    }
    return AXChartDescriptor(
      title: "Today against the usual band", summary: bandLabel, xAxis: hours, yAxis: degrees,
      additionalAxes: [], series: series)
  }

  /// Hours since local midnight as a clock time: `midnight`, `1:15 pm`, `noon`.
  static func spokenTime(_ hours: Double) -> String {
    guard hours.isFinite else { return Format.spokenMissing }
    let minutes = Int((hours * 60).rounded())
    let hour = minutes / 60 % 24
    let minute = minutes % 60
    if minute == 0 { return Format.hour(hour) }
    let clock = hour % 12 == 0 ? 12 : hour % 12
    return String(format: "%d:%02d %@", clock, minute, hour < 12 ? "am" : "pm")
  }
}
