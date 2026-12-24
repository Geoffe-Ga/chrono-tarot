import DrawService
import Foundation
import Journal
import TarotCore
import TestSupport

/// A draw service that always turns up one chosen card, so a test can say
/// which card is drawn, which way up, and whether it was saved.
struct FixedDrawService: CardDrawing {
  let position: CardPosition
  let orientation: Orientation
  let saveError: JournalError?

  func activeDeck() async throws(DrawServiceError) -> ResolvedDeck {
    do {
      return try await FixtureDeckSource.deck("fixture-deck")
    } catch {
      throw .deckUnavailable(error)
    }
  }

  func draw() async throws(DrawServiceError) -> CardDraw {
    let deck = try await activeDeck()
    return CardDraw(
      card: deck.card(position),
      orientation: orientation,
      deckName: deck.manifest.name,
      theme: deck.manifest.theme,
      imageURL: Repository.root,
      aspectRatio: deck.manifest.aspectRatio,
      drawnAt: Date(timeIntervalSince1970: 1_800_000_000),
      entryID: SequentialIDs.id(1),
      saveError: saveError,
    )
  }
}
