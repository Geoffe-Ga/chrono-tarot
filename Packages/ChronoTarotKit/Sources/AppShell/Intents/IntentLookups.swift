import DeckLibrary
import Foundation
import TarotCore

/// The card lookups the App Intents make, in the deck library the interface
/// reads (FR-SYS-2, docs/adr/0031).
///
/// It holds the library only as read-only browsing, so a lookup can draw
/// nothing and save nothing (docs/adr/0021), and it holds no view model, so
/// no screen changes. It asks for the active deck every time and keeps none,
/// so a deck the wearer chooses answers the next lookup.
struct IntentLookups {
  // MARK: Internal

  /// Where the active deck is read.
  let decks: any DeckBrowsing

  /// What to tell the wearer about the card `id` names: its name and upright
  /// meaning in the active deck, or that there is no such card, or that the
  /// deck could not be opened.
  func meaning(ofCard id: String) async -> LocalizedStringResource {
    guard let position = CardPosition(rawValue: id) else {
      return IntentLookupAnswer.noSuchCard
    }

    do {
      return try await IntentLookupAnswer.card(decks.activeDeck().card(position))
    } catch {
      return IntentLookupAnswer.deckFailed
    }
  }

  /// The cards `ids` name, in their order, without any that name none.
  ///
  /// When the deck cannot be opened the cards are still found, called
  /// "Card", because their identifiers do not depend on it. The intent then
  /// runs and says itself what is wrong, where a failure here would leave
  /// that to the system.
  func cards(withIDs ids: [String]) async -> [CardEntity] {
    let positions = ids.compactMap(CardPosition.init(rawValue:))
    do {
      let deck = try await decks.activeDeck()
      return positions.map { CardEntity(card: deck.card($0)) }
    } catch {
      return positions.map(CardEntity.init(unnamedAt:))
    }
  }

  /// The cards Reference's search finds for `query`, best first.
  func cards(matching query: String) async throws(CardQueryError) -> [CardEntity] {
    try await CardSearch(deck: activeDeck()).results(for: query).map(CardEntity.init(card:))
  }

  /// Every card, in the order Reference lists them.
  func allCards() async throws(CardQueryError) -> [CardEntity] {
    let deck = try await activeDeck()
    return CardGroup.allCases.flatMap(deck.cards(in:)).map(CardEntity.init(card:))
  }

  // MARK: Private

  /// The active deck, or the failure in the words a query shows.
  private func activeDeck() async throws(CardQueryError) -> ResolvedDeck {
    do {
      return try await decks.activeDeck()
    } catch {
      throw .deckFailed
    }
  }
}
