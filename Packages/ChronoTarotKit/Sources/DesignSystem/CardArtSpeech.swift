import SwiftUI

/// What VoiceOver finds in a card's art on its detail page: a button read by
/// what it does, when the art can be opened; an image read as gone, when the
/// art is gone and there are words for it; otherwise nothing. The modifiers
/// are the same either way, so the art keeps its identity, and its decode
/// task, as it decodes or fails to.
struct CardArtSpeech: ViewModifier {
  /// The button the art is, or `nil` when it opens nothing.
  let opening: ArtOpening?

  /// What is read for art that is gone, or `nil`.
  let goneLabel: String?

  func body(content: Content) -> some View {
    content
      .accessibilityElement(children: .ignore)
      .accessibilityLabel(Text(verbatim: opening?.label ?? goneLabel ?? ""))
      .accessibilityAddTraits(opening == nil ? .isImage : .isButton)
      .accessibilityAction { opening?.open() }
      .accessibilityHidden(opening == nil && goneLabel == nil)
      .accessibilityIdentifier("card.art")
  }
}
