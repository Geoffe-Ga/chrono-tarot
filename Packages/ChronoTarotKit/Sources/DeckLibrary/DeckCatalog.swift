import DeckStore
import Foundation
import TarotCore

/// Every deck a source holds, decoded, layered and checked: what the library
/// loads once and serves from then on.
struct DeckCatalog {
  // MARK: Lifecycle

  /// Decodes and resolves every pack, in the source's order.
  ///
  /// - Throws: the first pack's failure, naming it: a manifest or base text
  ///   that does not decode, a broken rule, or an identifier already taken.
  init(packs: [DeckPack]) throws(DeckLibraryError) {
    var resolved: [Entry] = []
    for pack in packs {
      let entry = try Entry(pack)
      guard !resolved.contains(where: { $0.deck.manifest.id == entry.deck.manifest.id }) else {
        throw .duplicateDeck(entry.deck.manifest.id)
      }

      resolved.append(entry)
    }
    self.entries = resolved
  }

  // MARK: Internal

  /// A resolved deck and the directory its images are in.
  struct Entry {
    // MARK: Lifecycle

    init(_ pack: DeckPack) throws(DeckLibraryError) {
      let name = pack.directory.lastPathComponent
      let manifest: DeckManifest
      do {
        manifest = try DeckManifest.decode(from: pack.manifest)
      } catch {
        throw .malformed(deck: name, error)
      }
      let base: BaseText
      do {
        base = try BaseText.decode(from: pack.baseText)
      } catch {
        throw .malformedBaseText(deck: name, error)
      }
      do {
        self.deck = try ResolvedDeck(manifest: manifest, base: base, files: pack.files)
      } catch {
        throw .invalid(deck: name, error)
      }
      self.directory = pack.directory
    }

    // MARK: Internal

    let deck: ResolvedDeck
    let directory: URL

    /// What anyone may see of the deck, whether or not they own it.
    var preview: DeckPreview {
      DeckPreview(deck: deck, images: previewImages, product: product)
    }

    /// What the deck is sold as, or `nil` if it is free.
    var product: DeckProduct? {
      switch deck.manifest.access {
      case .free: nil
      case let .premium(productID): DeckProduct(deckID: deck.manifest.id, productID: productID)
      }
    }

    /// Whether a wearer who has bought `bought` owns the deck: a free deck
    /// always, whatever they bought (IAP-7), and even while that is unknown.
    ///
    /// - Throws: ``DeckLibraryError/ownershipUnknown(_:)`` if the deck is
    ///   sold and what they bought is not known.
    func isOwned(having bought: DeckOwnership) throws(DeckLibraryError) -> Bool {
      guard product != nil else {
        return true
      }

      switch bought {
      case let .known(decks): return decks.contains(deck.manifest.id)
      case .unknown: throw .ownershipUnknown(deck.manifest.id)
      }
    }

    /// The images a wearer who has bought `bought` may see: every card's
    /// once they own the deck, and its preview cards' until then. This is
    /// the one place that rule is held (IAP-8, docs/adr/0035).
    func images(having bought: DeckOwnership) throws(DeckLibraryError) -> DeckImages {
      try isOwned(having: bought) ? DeckImages(directory: directory, showing: CardPosition.allCases) : previewImages
    }

    // MARK: Private

    private var previewImages: DeckImages {
      DeckImages(directory: directory, showing: deck.manifest.previewCards)
    }
  }

  /// The decks, in the source's order.
  let entries: [Entry]

  /// What every premium deck is sold as.
  var products: [DeckProduct] {
    entries.compactMap(\.product)
  }

  /// The deck with this identifier.
  func entry(id: String) throws(DeckLibraryError) -> Entry {
    guard let entry = entries.first(where: { $0.deck.manifest.id == id }) else {
      throw .deckNotFound(id)
    }

    return entry
  }

  /// The deck the app opens on: the first free one, in the source's order.
  func defaultEntry() throws(DeckLibraryError) -> Entry {
    guard let entry = entries.first(where: { $0.deck.manifest.access == .free }) else {
      throw .noFreeDeck
    }

    return entry
  }

  /// The deck in use by a wearer who chose `chosen` and has bought `bought`:
  /// the chosen deck while it is here and theirs, and the default deck
  /// otherwise (docs/adr/0030).
  ///
  /// - Throws: ``DeckLibraryError/ownershipUnknown(_:)`` if the chosen deck
  ///   is sold and what they bought is not known: the default deck would be
  ///   the wrong one if they own it.
  func activeEntry(chosen: String?, having bought: DeckOwnership) throws(DeckLibraryError) -> Entry {
    guard
      let entry = entries.first(where: { $0.deck.manifest.id == chosen }),
      try entry.isOwned(having: bought)
    else {
      return try defaultEntry()
    }

    return entry
  }
}
