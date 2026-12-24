import Foundation
import TarotCore

/// A card about to go on show on Draw, however it was come by: an ordinary
/// draw, or a card of the day just drawn or read from the journal.
struct ShownCard {
  /// What the reveal and card detail show.
  let detail: CardDetail

  /// The card as its deck has it, or `nil` for a card of the day, which is
  /// shown as the journal keeps it.
  let resolved: ResolvedCard?

  /// The colours of the deck it was drawn from, if the deck is here.
  let theme: DeckTheme?

  /// The journal entry it is saved as, if it was saved.
  let entryID: UUID?

  /// Its note.
  let note: String?
}
