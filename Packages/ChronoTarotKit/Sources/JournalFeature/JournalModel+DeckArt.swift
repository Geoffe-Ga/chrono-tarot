import DeckLibrary
public import Journal
import TarotCore

/// What the Journal reads from each entry's deck, once its rows' art is
/// found (docs/adr/0025): the card's thumbnail, and the name VoiceOver reads
/// for the card.
public extension JournalModel {
  /// The art a deck's rows show: its images, with the deck their aspect
  /// ratio and their cards' spoken names come from, or nothing, when the
  /// deck cannot be found.
  internal enum DeckArt: Equatable {
    /// The deck was found.
    case found(DeckImages, deck: ResolvedDeck)

    /// The deck could not be found, so its rows show a placeholder.
    case missing
  }

  /// The thumbnail of `entry`'s card in its deck (NFR-3), or `nil` if the
  /// deck could not be found, the entry is not loaded, or the wearer no
  /// longer owns the deck and the card is not one of its preview cards
  /// (IAP-8, docs/adr/0035).
  func thumbnail(for entry: JournalEntry) -> JournalThumbnail? {
    guard
      case let .found(images, deck) = art[entry.deckID],
      let url = images.url(.thumbnail, at: entry.position)
    else {
      return nil
    }

    return JournalThumbnail(url: url, aspectRatio: deck.artRatio)
  }

  /// Forgets the art of every deck but `owned`, the decks the wearer owns, so
  /// the rows of a deck they lost while another page was on screen show none
  /// of it as the wearer comes back (IAP-8). The next load that finds art
  /// finds its preview cards' again.
  func keepArt(ofDecks owned: Set<String>) {
    art = art.filter { owned.contains($0.key) }
  }

  /// The proportions of the placeholder `entry`'s detail shows: its deck's
  /// art's when the rows' art has found the deck, else a tall card's.
  internal func placeholderAspectRatio(for entry: JournalEntry) -> Double {
    guard case let .found(_, deck) = art[entry.deckID] else {
      return JournalThumbnail.placeholderAspectRatio
    }

    return deck.artRatio
  }

  /// The card's name as VoiceOver reads it in `entry`'s row and detail: for
  /// a card its deck prints untitled, the position's name rather than the
  /// numeral the entry shows (docs/SPEC.md 8.5); otherwise the name the
  /// entry saved. The entry saves no position name, so until its deck is
  /// found, or when it cannot be, this is the name the entry saved.
  func spokenTitle(of entry: JournalEntry) -> String {
    guard case let .found(_, deck) = art[entry.deckID] else {
      return entry.cardTitle
    }

    return entry.spokenTitle(in: deck)
  }
}

extension ResolvedDeck {
  /// The deck's art, width over height.
  var artRatio: Double {
    Double(manifest.aspectRatio.width) / Double(manifest.aspectRatio.height)
  }
}
