import DecksFeature
import DrawFeature
import JournalFeature
import ReferenceFeature

/// When the wearer is told that the deck they chose is gone (IAP-4,
/// docs/adr/0039). Only here are Draw, the Journal and the decks all in sight.
extension CompositionRoot {
  /// What the check for a lost deck runs on. The root view keys one task on
  /// it, which calls ``checkForLostDeck()`` (ARCH-8).
  var lostDeckKey: LostDeckCheck {
    LostDeckCheck(deckRead: shortcutsKey.deckRead, decks: decks.decks)
  }

  /// The lost deck to tell the wearer of now, or `nil` for none. The notice
  /// waits while a card is being drawn and turned over, and while anything is
  /// open over the page, and comes once that ends. A draw the wearer starts
  /// from the draw control puts it away until the card has landed.
  var lostDeckShown: LostDeck? {
    isLandingCard || isPresenting ? nil : lostDeck.waiting
  }

  /// Checks whether the deck the wearer chose is gone, once Draw has read its
  /// own: a failure meant for that first read, such as the UI tests' failing
  /// deck source (QE-8), is never used up here. Nobody else reads the decks
  /// at launch, and the wearer may never open Settings.
  func checkForLostDeck() async {
    guard lostDeckKey.deckRead else {
      return
    }

    await lostDeck.check()
  }

  // MARK: Private

  /// Whether a card is being drawn or is not yet face up.
  private var isLandingCard: Bool {
    draw.isDrawing || draw.phase.isUnderway
  }

  /// Whether Settings, card detail, a card's art at full width, a note or a
  /// question to delete is open.
  private var isPresenting: Bool {
    draw.destination != nil || isWritingNote || journal.confirmation != nil
      || reference.isArtOpen || journal.isArtOpen
  }
}
