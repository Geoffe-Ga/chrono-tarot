import SwiftUI

// MARK: - DrawOrb

/// The draw control at rest (docs/SPEC.md 6.3): a glass circle tinted by the
/// deck that answers touch, with a sparkle on it. It is a button, so
/// VoiceOver reads it as one, and its hit target is its whole circle. It is
/// also the screen's primary action, which Double Tap presses, while its
/// action says it answers Double Tap.
struct DrawOrb: View {
  let orb: OrbAction
  let diameter: Double
  let fill: Color
  let foreground: OrbForeground
  let appearance: GlassAppearance
  let style: MorphStyle
  let namespace: Namespace.ID

  var body: some View {
    Button(action: orb.action) {
      Self.glyph(diameter: diameter)
        .foregroundStyle(foreground.color)
        .frame(width: diameter, height: diameter)
        .contentShape(Circle())
        .modifier(StageSurface(
          shape: Circle(),
          fill: fill,
          appearance: appearance,
          style: style,
          isInteractive: true,
          namespace: namespace,
        ))
    }
    .buttonStyle(.plain)
    .handGestureShortcut(.primaryAction, isEnabled: orb.answersDoubleTap)
    .accessibilityLabel(orb.label)
    .accessibilityIdentifier(orb.identifier)
  }

  /// The sparkle on an orb `diameter` across, sized from the orb, not a
  /// text style: see ``OrbMetrics/glyphSize(diameter:)``. It is decoration:
  /// VoiceOver reads the orb's label, not the glyph.
  static func glyph(diameter: Double) -> some View {
    Image(systemName: "sparkles")
      .font(.system(size: OrbMetrics.glyphSize(diameter: diameter)))
      .accessibilityHidden(true)
  }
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
