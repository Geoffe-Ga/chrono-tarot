import DeckLibrary
import DesignSystem
import Journal
import TarotCore

/// The art the Journal finds through the read-only deck lookup
/// (docs/adr/0025): each deck's thumbnails for the rows, and one card's
/// full image for entry detail. A deck that cannot be found, because it was
/// removed or its pack cannot be read, is not a journal failure: the entry
/// keeps its own words (FR-JRN-10) and shows a placeholder. The library logs
/// why a pack could not be read.
extension DeckLookup {
  /// The art the rows of the deck `deckID` show: its images and aspect
  /// ratio, or nothing when it cannot be found.
  func rowArt(ofDeck deckID: String) async -> JournalModel.DeckArt {
    do {
      let deck = try await deck(id: deckID)
      let images = try await images(inDeck: deckID)
      return .found(images, aspectRatio: Self.aspectRatio(of: deck))
    } catch {
      return .missing
    }
  }

  /// The art of `entry`'s card for its detail: the card's full image, lying
  /// as it was drawn, at the deck's aspect ratio, in the deck's colours; or
  /// ``JournalEntryArt/missing`` when the deck cannot be found.
  func detailArt(of entry: JournalEntry) async -> JournalEntryArt {
    do {
      let deck = try await deck(id: entry.deckID)
      let url = try await imageURL(.card, at: entry.position, inDeck: entry.deckID)
      return .found(CardDetailArt(
        imageURL: url,
        aspectRatio: Self.aspectRatio(of: deck),
        isReversed: entry.orientation == .reversed,
        tint: deck.manifest.theme.gradient.map(DeckTint.init),
      ))
    } catch {
      return .missing
    }
  }

  /// `deck`'s art, width over height.
  private static func aspectRatio(of deck: ResolvedDeck) -> Double {
    let ratio = deck.manifest.aspectRatio
    return Double(ratio.width) / Double(ratio.height)
  }
}
