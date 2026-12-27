import DrawService
import Foundation
import Journal
import TarotCore

/// What the "Draw a card" intent answers once a draw has ended (FR-SYS-1).
///
/// A card is named as VoiceOver names it, so one the deck prints untitled is
/// spoken by its position's name (docs/SPEC.md 8.5), and its meaning is the
/// deck's own text for the way up it lies. A card that was not saved says so
/// between the two, so the wearer hears it before a long meaning (FR-DRAW-4).
enum IntentDrawAnswer {
  // MARK: Internal

  /// The answer when the deck cannot be loaded: nothing was drawn.
  static var deckFailed: LocalizedStringResource {
    LocalizedStringResource(
      "intent.drawCard.deckFailed",
      defaultValue: "The deck could not be opened, so no card was drawn. Try again.",
      bundle: AppShellCopy.bundleDescription,
    )
  }

  /// The answer for the card `draw` turned up.
  static func card(_ draw: CardDraw) -> LocalizedStringResource {
    let name = draw.card.spokenName
    let meaning = draw.card.meaning(draw.orientation).text
    switch draw.orientation {
    case .upright: return upright(name, meaning, saveError: draw.saveError)
    case .reversed: return reversed(name, meaning, saveError: draw.saveError)
    }
  }

  // MARK: Private

  private static func upright(
    _ name: String,
    _ meaning: String,
    saveError: JournalError?,
  ) -> LocalizedStringResource {
    switch saveError {
    case nil:
      LocalizedStringResource(
        "intent.drawCard.upright.saved",
        defaultValue: "\(name), upright. \(meaning)",
        bundle: AppShellCopy.bundleDescription,
      )

    case .unopenable:
      LocalizedStringResource(
        "intent.drawCard.upright.unopenable",
        defaultValue: """
        \(name), upright. Not saved, because your journal couldn't be opened. It hasn't been changed. \(meaning)
        """,
        bundle: AppShellCopy.bundleDescription,
      )

    case .duplicate,
         .missing,
         .unavailable,
         .unreadable:
      LocalizedStringResource(
        "intent.drawCard.upright.notSaved",
        defaultValue: "\(name), upright. Not saved to the journal. \(meaning)",
        bundle: AppShellCopy.bundleDescription,
      )
    }
  }

  private static func reversed(
    _ name: String,
    _ meaning: String,
    saveError: JournalError?,
  ) -> LocalizedStringResource {
    switch saveError {
    case nil:
      LocalizedStringResource(
        "intent.drawCard.reversed.saved",
        defaultValue: "\(name), reversed. \(meaning)",
        bundle: AppShellCopy.bundleDescription,
      )

    case .unopenable:
      LocalizedStringResource(
        "intent.drawCard.reversed.unopenable",
        defaultValue: """
        \(name), reversed. Not saved, because your journal couldn't be opened. It hasn't been changed. \(meaning)
        """,
        bundle: AppShellCopy.bundleDescription,
      )

    case .duplicate,
         .missing,
         .unavailable,
         .unreadable:
      LocalizedStringResource(
        "intent.drawCard.reversed.notSaved",
        defaultValue: "\(name), reversed. Not saved to the journal. \(meaning)",
        bundle: AppShellCopy.bundleDescription,
      )
    }
  }
}
