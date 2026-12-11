import SwiftUI

/// The live line above the tiles: when the newest reading was taken and how old it is, and under
/// it, when the last read failed, why the snapshot on screen is the saved one.
///
/// The age counts on the phone's clock while the app is open, with no network read. Past the stale
/// limit the line takes the web's stale style (a hollow dot and a hatched chip), and the chip's
/// words say it is stale, so neither state rests on colour alone.
struct DataAgeNote: View {
  /// When the newest reading was taken, or nil when the station has none.
  let observedAtMs: Int64?
  /// The station's time zone, for the time of the reading. Nil when the snapshot's zone is not one
  /// the phone knows: the time then shows as missing rather than in a guessed zone.
  let timeZone: TimeZone?
  /// Why the snapshot on screen is the saved one, or nil when it is the newest read.
  let refreshFailure: LoadFailure?

  /// The words under the live line for each failed read. The offline words are the prototype
  /// board's; the others are the product lead's (#23).
  static func note(for failure: LoadFailure) -> String {
    switch failure {
    case .unreachable: "Offline. Showing the last saved snapshot."
    case .unreadable: "Could not refresh"
    case .unsupportedSchemaVersion(let version):
      "The server sends snapshot version \(version), which this app cannot read."
    }
  }

  @Environment(\.dynamicTypeSize) private var typeSize

  var body: some View {
    VStack(alignment: .leading, spacing: .token(.s1)) {
      // Ticks each minute of the age, counted from the reading, so the words change on time. The
      // tick lands just past each whole minute, because the age turns stale just past 15 minutes.
      TimelineView(.periodic(from: (readingDate ?? .now).addingTimeInterval(0.001), by: 60)) {
        context in
        line(DataAge(observedAtMs: observedAtMs, now: context.date))
      }
      if let refreshFailure {
        Text(Self.note(for: refreshFailure))
          .lexend(.body, relativeTo: .subheadline)
          .foregroundStyle(Color.token(.ink2))
      }
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    .accessibilityElement(children: .combine)
  }

  private var readingDate: Date? {
    observedAtMs.map { Date(snapshotMs: $0) }
  }

  /// The time of the reading, in ink, or nil without a reading.
  private func stamp(_ text: String?) -> Text? {
    text.map { Text($0).fontWeight(.medium).foregroundStyle(Color.token(.ink)) }
  }

  private func line(_ age: DataAge) -> some View {
    let stampText = stampText
    // Side by side, or the age on a line of its own: at accessibility sizes, and for the stale
    // chip, which does not fit beside the time on a phone. One layout that changes axis, so each
    // part stays the same element as it grows (CONTRIBUTING, Accessibility).
    let stacked = typeSize.isAccessibilitySize || age.isStale
    let layout =
      stacked
      ? AnyLayout(VStackLayout(alignment: .leading, spacing: .token(.s1)))
      : AnyLayout(HStackLayout(spacing: .token(.s1)))
    return layout {
      HStack(spacing: .token(.s2)) {
        dot(stale: age.isStale)
        stamp(stampText)
      }
      // The time keeps its line; the age's words wrap first when the two do not fit.
      .layoutPriority(1)
      if age.isStale {
        StaleChip(text: age.text)
      } else {
        Text(stampText == nil || stacked ? age.text : "· \(age.text)")
      }
    }
    .lexend(.body, relativeTo: .subheadline)
    .foregroundStyle(Color.token(.ink2))
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(Self.spokenLine(age, stamp: stampText))
  }

  /// The live line as VoiceOver says it: `Newest reading Wed, Dec 9, 10:49 pm. Stale: 1 day 14
  /// hours old`. The stale chip's hatch and the hollow dot are drawn only; these words carry them.
  static func spokenLine(_ age: DataAge, stamp: String?) -> String {
    guard let stamp else { return age.spokenText }
    return "Newest reading \(Format.spokenTime(stamp)). \(age.spokenText)"
  }

  /// The time of the reading, `missing` in a zone the phone does not know; nil without a reading.
  private var stampText: String? {
    observedAtMs.map { Format.stamp($0, in: timeZone) }
  }

  /// The live dot: filled while the reading is fresh, hollow once it is stale.
  private func dot(stale: Bool) -> some View {
    ZStack {
      if stale {
        Circle().strokeBorder(Color.token(.ink3), lineWidth: 1.5)
      } else {
        Circle().fill(Color.token(.rainBar))
      }
    }
    .frame(width: dotSize, height: dotSize)
    .accessibilityHidden(true)
  }

  @ScaledMetric(relativeTo: .subheadline) private var dotSize = CGFloat.token(.s2)
}

/// The web's stale chip: a hatched swatch and the age in words, in a pill.
private struct StaleChip: View {
  let text: String

  @ScaledMetric(relativeTo: .subheadline) private var swatch = CGFloat.token(.hatchSwatch)

  var body: some View {
    HStack(spacing: .token(.s1)) {
      HatchSwatch()
        .frame(width: swatch, height: swatch)
        .accessibilityHidden(true)
      // The words wrap at the largest text sizes rather than widen the page.
      Text(text).fontWeight(.semibold)
    }
    .padding(.horizontal, .token(.s2))
    .overlay(Capsule().strokeBorder(Color.token(.ruleStrong), lineWidth: 1))
  }
}

/// A chip swatch of the gap hatch: 135 degree stripes in `hatch` over the ground.
private struct HatchSwatch: View {
  var body: some View {
    let stripe = CGFloat.token(.hatchChipStripe)
    let step = CGFloat.token(.hatchChipRepeat)
    Canvas { context, size in
      context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(.token(.ground)))
      var stripes = Path()
      var x = -size.height
      while x < size.width + size.height {
        // A 135 degree stripe runs from top right down to bottom left.
        stripes.move(to: CGPoint(x: x + size.height, y: 0))
        stripes.addLine(to: CGPoint(x: x, y: size.height))
        x += step
      }
      context.stroke(stripes, with: .color(.token(.hatch)), lineWidth: stripe)
    }
    .clipShape(RoundedRectangle(cornerRadius: .token(.radiusCell)))
  }
}
