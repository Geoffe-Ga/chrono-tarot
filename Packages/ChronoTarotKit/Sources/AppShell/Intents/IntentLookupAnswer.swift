import Foundation
import TarotCore

/// What the "Look up a card" intent answers (FR-SYS-2).
///
/// A card is named as VoiceOver names it, as in ``IntentDrawAnswer``, and the
/// meaning is the deck's own upright text. "Upright" is said, so the wearer
/// knows which of the card's two meanings it is.
enum IntentLookupAnswer {
  /// The answer when the deck cannot be opened, so no meaning can be read.
  static var deckFailed: LocalizedStringResource {
    LocalizedStringResource(
      "intent.lookUpCard.deckFailed",
      defaultValue: "The deck could not be opened, so the card could not be looked up. Try again.",
      bundle: AppShellCopy.bundleDescription,
    )
  }

  /// The answer when an identifier names no card this version knows.
  static var noSuchCard: LocalizedStringResource {
    LocalizedStringResource(
      "intent.lookUpCard.noSuchCard",
      defaultValue: "That card is no longer in ChronoTarot. Choose another card.",
      bundle: AppShellCopy.bundleDescription,
    )
  }

  /// The answer for `card`.
  static func card(_ card: ResolvedCard) -> LocalizedStringResource {
    LocalizedStringResource(
      "intent.lookUpCard.upright",
      defaultValue: "\(card.spokenName), upright. \(card.upright.text)",
      bundle: AppShellCopy.bundleDescription,
    )
  }
}
