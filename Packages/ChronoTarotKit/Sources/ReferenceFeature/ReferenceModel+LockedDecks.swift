import DeckLibrary
import os
public import TarotCore

/// The decks the wearer does not own, of which Reference shows the preview
/// cards and nothing else (FR-REF-8, IAP-8, docs/adr/0035).
///
/// Everything here comes from the library's ``DeckPreview``s, which hold no
/// other card, so there is no rule here to forget. A preview card is not
/// recorded as viewed: the cards last viewed are shown in the active deck.
public extension ReferenceModel {
  /// The decks the wearer does not own, in the library's order. Empty until
  /// the active deck is read.
  var lockedDeckRows: [ReferenceLockedDeck] {
    lockedDecks.map { ReferenceLockedDeck(id: $0.id, name: $0.name, count: $0.cards.count) }
  }

  /// Pushes the preview cards of the deck `id`, if the wearer does not own
  /// it, with no card in focus yet.
  func open(lockedDeck id: String) {
    if preview(ofDeck: id) != nil, push(.lockedDeck(id)) {
      focus.clear()
    }
  }

  /// Pushes the detail of a preview card of the deck `id`, upright. A card
  /// that is not one of its preview cards is not opened.
  func open(_ position: CardPosition, inLockedDeck id: String) {
    if detail(for: position, inLockedDeck: id) != nil {
      push(.previewCard(position, deck: id))
    }
  }

  /// The name of the deck `id`, or `nil` if it is not one of the locked decks.
  func name(ofLockedDeck id: String) -> String? {
    preview(ofDeck: id)?.name
  }

  /// The preview cards of the deck `id`, in its manifest's order, each with
  /// its thumbnail. Empty if it is not one of the locked decks.
  func rows(inLockedDeck id: String) -> [ReferenceCardRow] {
    guard let preview = preview(ofDeck: id) else {
      return []
    }

    return preview.cards.compactMap { card in
      ReferenceCardRow(card: card, images: preview.images, aspectRatio: preview.aspectRatio)
    }
  }

  /// The detail of a preview card of the deck `id`, lying the way its page
  /// does, or `nil` if the card is not one of them.
  func detail(for position: CardPosition, inLockedDeck id: String) -> ReferenceCardDetail? {
    guard let preview = preview(ofDeck: id), let card = preview.cards.first(where: { $0.position == position }) else {
      return nil
    }

    return ReferenceCardDetail(
      card: card,
      groupName: preview.groups[position.group],
      orientation: orientation(of: .previewCard(position, deck: id)),
      images: preview.images,
      aspectRatio: preview.aspectRatio,
    )
  }

  // MARK: Internal

  /// Reads the previews again. A deck the wearer owns now leaves the list,
  /// and its preview pages leave the path. A read that was cancelled, or
  /// that a newer one overtook, changes nothing.
  internal func loadLockedDecks() async {
    lockedDeckReads += 1
    let read = lockedDeckReads
    do {
      let found = try await library.lockedDecks()
      guard !Task.isCancelled, read == lockedDeckReads else {
        return
      }

      lockedDecks = found
      if let gone = path.firstIndex(where: isGone) {
        path.removeSubrange(gone...)
      }
    } catch {
      Self.previewLogger.error("Reference could not read the previews: \(String(describing: error), privacy: .public)")
    }
  }

  // MARK: Private

  private static let previewLogger = Logger(subsystem: "com.creekmasons.ChronoTarot", category: "ReferenceFeature")

  private func preview(ofDeck id: String) -> DeckPreview? {
    lockedDecks.first { $0.id == id }
  }

  /// Whether `route` shows the preview of a deck that is no longer locked.
  private func isGone(_ route: ReferenceRoute) -> Bool {
    switch route {
    case .card,
         .group: false
    case let .lockedDeck(id),
         let .previewCard(_, deck: id): preview(ofDeck: id) == nil
    }
  }
}
