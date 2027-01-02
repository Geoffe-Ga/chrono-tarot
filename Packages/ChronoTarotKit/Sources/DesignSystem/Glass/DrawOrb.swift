import SwiftUI

// MARK: - DrawOrb

/// The draw control at rest (docs/SPEC.md 6.3): a raised, round button tinted
/// by the deck, with cards on it (``OrbButtonStyle``). It is a button, so
/// VoiceOver reads it as one, and its hit target is its whole circle. It is
/// also the screen's primary action, which Double Tap presses, while its
/// action says it answers Double Tap.
struct DrawOrb: View {
  // MARK: Internal

  let orb: OrbAction
  let diameter: Double
  let fill: Color
  let foreground: OrbForeground
  let appearance: GlassAppearance
  let style: MorphStyle
  let namespace: Namespace.ID

  var body: some View {
    Button(action: orb.action) {
      Self.glyph(diameter: diameter).foregroundStyle(foreground.color)
    }
    .buttonStyle(OrbButtonStyle(
      diameter: diameter,
      fill: fill,
      attracts: orb.attracts,
      reduceMotion: reduceMotion,
      surface: StageSurface(
        shape: Circle(),
        fill: fill,
        appearance: appearance,
        style: style,
        namespace: namespace,
      ),
    ))
    .handGestureShortcut(.primaryAction, isEnabled: orb.answersDoubleTap)
    .accessibilityLabel(orb.label)
    .accessibilityIdentifier(orb.identifier)
  }

  /// The cards on an orb `diameter` across, sized from the orb, not a text
  /// style: see ``OrbMetrics/glyphSize(diameter:)``. They say what the orb
  /// does now that no words do (#281), and are decoration to VoiceOver, which
  /// reads the orb's label.
  static func glyph(diameter: Double) -> some View {
    Image(systemName: "rectangle.portrait.on.rectangle.portrait.angled.fill")
      .font(.system(size: OrbMetrics.glyphSize(diameter: diameter)))
      .accessibilityHidden(true)
  }

  // MARK: Private

  @Environment(\.accessibilityReduceMotion) private var reduceMotion
}

// MARK: - Previews

#Preview("Orb, glass and opaque") {
  @Previewable @Namespace var namespace
  let orb = OrbAction(label: Text(verbatim: "Draw a card"), identifier: "draw.button") {
    // A preview draws nothing.
  }
  let gold = DeckTint(red: 0xC9, green: 0xA2, blue: 0x27).color
  HStack {
    ForEach([GlassAppearance.glass, .opaque], id: \.self) { appearance in
      DrawOrb(
        orb: orb,
        diameter: 70,
        fill: gold,
        foreground: .dark,
        appearance: appearance,
        style: .morph,
        namespace: namespace,
      )
    }
  }
  .background { DeckGradient(stops: [DeckTint(red: 0x2A, green: 0x1B, blue: 0x5E)]) }
}
