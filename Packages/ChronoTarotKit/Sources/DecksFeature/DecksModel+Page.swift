import DeckLibrary
import DeckStore
import os

/// The page of a deck the wearer does not own (FR-DECK-3, docs/adr/0035):
/// its preview cards, its description, its price and a Buy button.
///
/// What it offers follows the list, which AppShell has read again each time
/// what the wearer owns may have changed. So a deck bought here, or on
/// another device, turns from Buy to Use This Deck while its page is open.
public extension DecksModel {
  /// What the open deck's page shows, or `nil` while none is open.
  var page: DeckPage? {
    guard let id = openedDeckID else {
      return nil
    }
    guard status != .failed, !previewFailed else {
      return .failed
    }
    guard let preview, let deck = decks.first(where: { $0.id == id }) else {
      return .loading
    }

    return .ready(preview, offer(of: deck))
  }

  /// What went wrong with the open deck's last purchase, which the page
  /// says, or `nil` if nothing did.
  var purchaseProblem: PurchaseProblem? {
    lastProblem?.deckID == openedDeckID ? lastProblem?.problem : nil
  }

  /// The wearer taps a deck they do not own: its page opens. An owned deck
  /// has none, since a tap on it makes it active.
  func open(_ id: String) {
    if decks.contains(where: { $0.id == id && !$0.isOwned }) {
      openedDeckID = id
    }
  }

  /// Settings opens on its list, whatever page it was closed on. A deck that
  /// was waiting for approval can be asked for again (``waitingDeckIDs``).
  /// What was asked for and never begun is dropped here as well as on
  /// closing.
  func openOnList() {
    openedDeckID = nil
    waitingDeckIDs = []
    restoreOutcome = nil
    dropUnbegunRequests()
  }

  /// Drops a purchase or a restore that was asked for and never begun: the
  /// App Store's sheet comes only in answer to a tap (IAP-5). One under way
  /// goes on.
  ///
  /// Settings calls it as it closes, so nothing is left for the next opening
  /// to begin. SwiftUI does not promise that a view's `onAppear` runs before
  /// its tasks, so dropping it on opening alone would rest on their order.
  func dropUnbegunRequests() {
    if !isPurchasing {
      buying = nil
    }
    if !isRunningRestore {
      isRestoring = false
    }
  }

  /// Reads the open deck's preview, and then asks the store for its price.
  /// The page's task runs it (ARCH-8), so opening a page again asks again.
  /// An answer for a page that is no longer open changes nothing.
  func loadPage() async {
    guard let id = openedDeckID else {
      return
    }

    let found: DeckPreview
    do {
      found = try await library.preview(ofDeck: id)
    } catch {
      if isOpen(id) {
        Self.pageLogger.error("A deck's page could not be read: \(String(describing: error), privacy: .public)")
        previewFailed = true
      }
      return
    }
    guard isOpen(id) else {
      return
    }

    preview = found
    guard let product = found.product else {
      return
    }

    let answer = await store.price(of: product)
    if isOpen(id) {
      price = answer.map(DeckPrice.known) ?? .unavailable
    }
  }

  /// The wearer taps Buy. Ignored unless the open deck is for sale, so a
  /// second tap buys nothing twice, and while purchases are being restored.
  /// The view answers it with ``completePurchase()``.
  func requestPurchase() {
    guard case let .ready(preview, .forSale) = page, let product = preview.product, buying == nil, !isRestoring else {
      return
    }

    lastProblem = nil
    restoreOutcome = nil
    buying = product
    purchasesAsked += 1
  }

  /// Asks the store to sell the deck asked for, if one was, and then reads
  /// the list again, so what is offered next is what the library says is
  /// owned, never what the store answered. Closing the page or the sheet
  /// does not undo a purchase under way.
  ///
  /// How it ended is noted once the list has been read, so the haptic plays
  /// as the page changes (UX-5).
  func completePurchase() async {
    guard let product = buying, !isPurchasing else {
      return
    }

    isPurchasing = true
    defer { isPurchasing = false }
    let outcome = await store.buy(product)
    await load()
    buying = nil
    note(outcome, of: product.deckID)
  }

  // MARK: Private

  private static let pageLogger = Logger(subsystem: "com.creekmasons.ChronoTarot", category: "DecksFeature")

  /// What is offered for `deck`, whose page is open.
  private func offer(of deck: CatalogDeck) -> DeckOffer {
    guard !deck.isOwned else {
      return deck.isActive ? .inUse : .owned
    }

    // One purchase at a time, whichever deck it is for.
    guard buying == nil else {
      return .buying
    }
    guard !waitingDeckIDs.contains(deck.id) else {
      return .waitingForApproval
    }

    return switch price {
    case .finding: .findingPrice
    case .unavailable: .noPrice
    case let .known(price): .forSale(price: price)
    }
  }

  /// Notes how the purchase of the deck `id` ended, for the page to say and
  /// the view to play. A problem is counted only while the page that says it
  /// is open, since a haptic never carries meaning alone (UX-5).
  private func note(_ outcome: PurchaseOutcome, of id: String) {
    if outcome == .bought {
      purchasesMade += 1
    }
    if outcome == .pending {
      waitingDeckIDs.insert(id)
    }
    guard openedDeckID == id else {
      return
    }

    if let problem = PurchaseProblem(outcome) {
      lastProblem = (id, problem)
      purchaseFailures += 1
      noteEnding(problem.copy)
    } else if outcome != .cancelled {
      noteEnding(outcome == .pending ? .waitingForApproval : .deckOwned)
    }
  }

  /// Whether the page of the deck `id` is still open, for the task asking.
  private func isOpen(_ id: String) -> Bool {
    !Task.isCancelled && openedDeckID == id
  }
}
