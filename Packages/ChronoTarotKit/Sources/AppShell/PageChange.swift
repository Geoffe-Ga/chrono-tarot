/// What the root's page reactions run on: a change of any part runs
/// `CompositionRoot.pageChanged()` again (ARCH-8).
///
/// The area part runs it on every change of page, so Draw always knows
/// whether it is on screen, and swiping to Reference loads its deck while
/// swiping away cancels a load still running. The Retry part runs it on each
/// Retry of Reference. Once Reference's deck is read, a load reads only the
/// previews of the decks not owned. The deck part runs it when the active
/// deck changes (FR-DECK-2), and the owned part when what is owned does. The
/// deletes part runs it when a delete in the Journal lands, which may be after
/// the wearer came back to Draw, so Draw asks again whether today has a card.
public struct PageChange: Hashable, Sendable {
  /// The area on screen.
  public let area: Area

  /// How many Retries of Reference's deck have been asked for.
  public let referenceAttempt: Int

  /// The active deck, as the Decks list last read it, or `nil` before that.
  public let activeDeckID: String?

  /// The decks the wearer owns, as the Decks list last read them, so
  /// Reference drops the preview of a deck once it is theirs
  /// (docs/adr/0035).
  public let ownedDeckIDs: Set<String>

  /// How many times entries have been deleted in the Journal.
  public let journalDeletes: Int
}
