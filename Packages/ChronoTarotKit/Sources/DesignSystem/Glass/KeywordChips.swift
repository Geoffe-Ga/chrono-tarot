public import SwiftUI

/// A meaning's keywords as glass chips, in one `GlassEffectContainer`, so
/// chips set close together flow into each other (docs/SPEC.md 6.3, DS-1,
/// DS-3). They wrap onto as many rows as they need and never truncate
/// (A11Y-2). They wear the deck's dark surface, not its accent, so their
/// words read on them (docs/adr/0040).
///
/// Under Reduce Transparency or Increase Contrast, and wherever glass is not
/// drawn, each chip is an opaque fill wearing an edge (UX-2), the same
/// decision as the orb's surface (``SurfaceFinish``). VoiceOver reads the set
/// as one element: the keywords as a list, in order. With no keywords there
/// is nothing to show.
public struct KeywordChips: View {
  // MARK: Lifecycle

  /// Chips for `keywords`, in order.
  public init(keywords: [String]) {
    self.keywords = keywords
  }

  // MARK: Public

  public var body: some View {
    if let label = Self.accessibilityLabel(for: keywords) {
      chips(finish: Self.finish(
        appearance: GlassAppearance(reduceTransparency: reduceTransparency, contrast: contrast),
        glassAvailable: LiquidGlass.isAvailable,
      ))
      .accessibilityElement(children: .ignore)
      .accessibilityLabel(Text(verbatim: label))
    }
  }

  // MARK: Internal

  /// What VoiceOver reads for the set: the keywords as a list in the
  /// wearer's language, "union, mutual regard, and a fair exchange". With
  /// no keywords there is nothing to read, so the chips show nothing, not
  /// even an empty element for VoiceOver to land on.
  static func accessibilityLabel(for keywords: [String]) -> String? {
    keywords.isEmpty ? nil : keywords.formatted(.list(type: .and))
  }

  /// How the chips are finished in `appearance`, where glass is
  /// `glassAvailable` or not. A chip never reacts to touch: it is not a
  /// control.
  static func finish(appearance: GlassAppearance, glassAvailable: Bool) -> SurfaceFinish {
    SurfaceFinish.decide(
      appearance: appearance,
      glassAvailable: glassAvailable,
      isInteractive: false,
      isLuminanceReduced: false,
    )
  }

  // MARK: Private

  @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
  @Environment(\.colorSchemeContrast) private var contrast

  private let keywords: [String]

  /// The chips, finished as `finish` says: glass chips share one container.
  @ViewBuilder
  private func chips(finish: SurfaceFinish) -> some View {
    if #available(macOS 26.0, *), case .glass = finish {
      GlassEffectContainer(spacing: Spacing.chipMerge) { flow(finish: finish) }
    } else {
      flow(finish: finish)
    }
  }

  /// The keywords laid out in rows, each chip finished as `finish` says.
  private func flow(finish: SurfaceFinish) -> some View {
    ChipFlow(spacing: Spacing.small) {
      ForEach(Array(keywords.enumerated()), id: \.offset) { _, keyword in
        label(keyword).modifier(ChipSurface(finish: finish))
      }
    }
  }

  /// One keyword's words, padded within its chip.
  private func label(_ keyword: String) -> some View {
    Text(verbatim: keyword)
      .font(Typography.caption)
      .foregroundStyle(Palette.onDeck)
      .fixedSize(horizontal: false, vertical: true)
      .padding(.horizontal, Spacing.medium)
      .padding(.vertical, Spacing.small)
  }
}
