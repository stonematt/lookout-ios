import Accessibility
import SwiftUI

/// Hands a chart's audio graph to SwiftUI, for `accessibilityChartDescriptor`. VoiceOver plays it
/// from the Audio Graph rotor item on the chart's one element.
struct AudioGraph: AXChartDescriptorRepresentable {
  let descriptor: AXChartDescriptor

  func makeChartDescriptor() -> AXChartDescriptor { descriptor }
}
