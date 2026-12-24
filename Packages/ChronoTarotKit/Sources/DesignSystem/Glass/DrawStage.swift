public import SwiftUI

/// The draw control and the card it becomes (docs/SPEC.md 6.3): the glass orb
/// under its prompt, which morphs into the drawn card's outline, which gives
/// way to the card.
///
/// The stage owns the morph's namespace and its one `GlassEffectContainer`,
/// and reads the wearer's accessibility settings itself, so the feature that
/// uses it holds layout only (ARCH-12) and passes in what to show:
/// - Reduce Transparency or Increase Contrast make the orb and outline
///   opaque (``GlassAppearance``).
/// - Reduce Motion makes the morph a cross-fade (``MorphStyle``).
/// - Always On, when the screen dims, moves nothing (UX-6).
///
/// The outline is glass only while it is the outline. Once the stage shows
/// the card, nothing glass is left on it (DS-1), and glass never sits on
/// glass (DS-4). `prompt` and `card` are built by the caller when it makes
/// the stage, so whatever they hold is laid out with the caller.
public struct DrawStage<Prompt: View, Card: View>: View {
  // MARK: Lifecycle

  /// A stage showing `phase`. The orb is tinted with `tint`, or the neutral
  /// token while there is none, and wears its glyph in `foreground`; `orb`
  /// says what pressing it does. `prompt` sits above the orb, and `card` is
  /// shown at the outline and after it, framed as the card will be.
  public init(
    phase: DrawStagePhase,
    tint: DeckTint?,
    foreground: OrbForeground,
    orb: OrbAction,
    prompt: Prompt,
    card: Card,
  ) {
    self.phase = phase
    self.tint = tint
    self.foreground = foreground
    self.orb = orb
    self.prompt = prompt
    self.card = card
  }

  // MARK: Public

  public var body: some View {
    let appearance = GlassAppearance(reduceTransparency: reduceTransparency, contrast: contrast)
    let style = MorphStyle(reduceMotion: reduceMotion)
    ZStack {
      switch phase {
      case .orb:
        // The first layout that fits the height wins (OrbStageFit): the orb
        // under the words, or, where the words leave less than a tap target
        // at large Dynamic Type, the words and the smallest orb scrolling,
        // so the orb never lies over the words.
        ViewThatFits(in: .vertical) {
          ForEach(OrbStageFit.allCases, id: \.self) { fit in
            orbLayout(fit, appearance: appearance, style: style)
          }
        }

      case .card,
           .outline:
        card.background {
          if phase == .outline {
            outline(appearance: appearance, style: style)
          }
        }
      }
    }
    .modifier(GlassStage(appearance: appearance))
    .animation(Motion.animation(into: phase, style: style, isLuminanceReduced: isLuminanceReduced), value: phase)
    // A Debug build launched by a UI test names the reveal style this stage
    // chose, from the Reduce Motion it read, to accessibility (QE-8).
    #if DEBUG
    .modifier(ReduceMotionProbing(reduceMotion: reduceMotion))
    #endif
  }

  // MARK: Private

  @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
  @Environment(\.colorSchemeContrast) private var contrast
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @Environment(\.isLuminanceReduced) private var isLuminanceReduced
  @Namespace private var namespace

  private let phase: DrawStagePhase
  private let tint: DeckTint?
  private let foreground: OrbForeground
  private let orb: OrbAction
  private let prompt: Prompt
  private let card: Card

  /// The orb and the outline: the deck's accent, or the neutral token while
  /// there is none.
  private var fill: Color {
    tint?.color ?? Palette.neutralOrb
  }

  /// The words and the orb under them, laid out as `fit` says.
  @ViewBuilder
  private func orbLayout(_ fit: OrbStageFit, appearance: GlassAppearance, style: MorphStyle) -> some View {
    if fit.scrolls {
      ScrollView {
        VStack(spacing: Spacing.medium) {
          prompt
          orbButton(diameter: fit.orbDiameter(width: .zero, height: .zero), appearance: appearance, style: style)
        }
      }
    } else {
      VStack(spacing: Spacing.medium) {
        prompt
        GeometryReader { proxy in
          orbButton(
            diameter: fit.orbDiameter(width: proxy.size.width, height: proxy.size.height),
            appearance: appearance,
            style: style,
          )
          .frame(width: proxy.size.width, height: proxy.size.height)
        }
        .frame(minHeight: fit.minimumOrbHeight)
      }
    }
  }

  /// The orb, `diameter` across.
  private func orbButton(diameter: Double, appearance: GlassAppearance, style: MorphStyle) -> some View {
    DrawOrb(
      orb: orb,
      diameter: diameter,
      fill: fill,
      foreground: foreground,
      appearance: appearance,
      style: style,
      namespace: namespace,
    )
  }

  /// The card's outline, which the orb becomes: glass around the space the
  /// card will fill, whose glass does not react to touch.
  private func outline(appearance: GlassAppearance, style: MorphStyle) -> some View {
    Color.clear.modifier(StageSurface(
      shape: RoundedRectangle(cornerRadius: Corner.card),
      fill: fill,
      appearance: appearance,
      style: style,
      isInteractive: false,
      namespace: namespace,
    ))
  }
}

#Preview("Morph: tap to toggle") {
  @Previewable @State var phase = DrawStagePhase.orb
  let gold = DeckTint(red: 0xC9, green: 0xA2, blue: 0x27)
  DrawStage(
    phase: phase,
    tint: gold,
    foreground: .dark,
    orb: OrbAction(label: Text(verbatim: "Draw a card"), identifier: "draw.button") { phase = .outline },
    prompt: Text(verbatim: "Tap the orb for a card").font(Typography.body),
    card: Button {
      phase = phase == .outline ? .card : .orb
    } label: {
      CardBack(aspectRatio: 0.6).opacity(phase == .card ? 1 : 0)
    }
    .buttonStyle(.plain),
  )
  .background { DeckGradient(stops: [gold]) }
}
