public import DeckLibrary
public import DeckStore
public import Observation
import os

/// The Decks list's state: every deck in the catalog, which the wearer owns,
/// and which is active (FR-DECK-1, FR-DECK-2, docs/adr/0030), and the page of
/// one the wearer does not own, where it can be bought (FR-DECK-3,
/// docs/adr/0035).
///
/// It reads and chooses through ``DeckChoosing``, which decides both: this
/// model keeps only what the list shows. A choice is written from the view's
/// task (ARCH-8), and the list is then read again, so what it marks active is
/// what Draw, Reference and the intents use, never what was tapped.
@MainActor
@Observable
public final class DecksModel {
  // MARK: Lifecycle

  /// A model over `library`, whose decks `store` sells. Nothing is read
  /// until ``load()``. `announce` tells a VoiceOver user how a restore ended:
  /// it posts to VoiceOver unless a test records it instead.
  public init(
    library: any DeckChoosing,
    store: any DeckSelling,
    announce: @escaping @MainActor (RestoreAnnouncement) -> Void = { $0.post() },
  ) {
    self.library = library
    self.store = store
    self.announceRestore = announce
  }

  // MARK: Public

  /// Where the list stands. Loading until the first ``load()`` answers.
  public private(set) var status = DecksStatus.loading

  /// Every deck: the ones the wearer owns first, then the others. Empty
  /// until they are read, and when they cannot be.
  public private(set) var decks: [CatalogDeck] = []

  /// The identifier of the active deck as last read, or `nil` before the
  /// first read. AppShell tells Draw and Reference each time it changes.
  public private(set) var activeDeckID: String?

  /// How many choices have been asked for. The view's task that writes them
  /// is keyed on it (ARCH-8).
  public private(set) var choicesAsked = 0

  /// How many purchases have been asked for. The view's task that makes them
  /// is keyed on it (ARCH-8).
  public internal(set) var purchasesAsked = 0

  /// How many purchases have gone through. The view plays the system's
  /// success as it rises (UX-5).
  public internal(set) var purchasesMade = 0

  /// How many purchases have ended in a problem the open page shows. The
  /// view plays the system's failure as it rises (UX-5).
  public internal(set) var purchaseFailures = 0

  /// How many times the wearer has asked to restore their purchases. The
  /// view's task that does it is keyed on it (ARCH-8).
  public internal(set) var restoresAsked = 0

  /// How many restores ended with what was bought owned. The view plays the
  /// system's success as it rises (UX-5).
  public internal(set) var restoresMade = 0

  /// How many restores ended in a problem. The view plays the system's
  /// failure as it rises (UX-5).
  public internal(set) var restoreFailures = 0

  /// Whether purchases are being restored, from the tap until the list has
  /// been read again.
  public internal(set) var isRestoring = false

  /// How the last restore ended, until another is asked for, a deck is
  /// bought, or a page opens or closes.
  public internal(set) var restoreOutcome: RestoreOutcome?

  /// How many restores and purchases have ended in a line that says how. The
  /// list and a deck's page scroll to it as this rises (UX-5).
  public internal(set) var endings = 0

  /// The deck whose page is open, or `nil` for the list (ARCH-11). The
  /// navigation stack's binding writes it when the wearer goes back. A page
  /// opens with nothing known of its deck, so the last one never shows on it.
  public var openedDeckID: String? {
    didSet {
      if openedDeckID != oldValue {
        preview = nil
        previewFailed = false
        price = .finding
        lastProblem = nil
        restoreOutcome = nil
      }
    }
  }

  /// The identifiers of the decks the wearer owns, as last read. AppShell
  /// has Reference and the Journal read again each time they change.
  public var ownedDeckIDs: Set<String> {
    Set(decks.filter(\.isOwned).map(\.id))
  }

  /// Reads the catalog. The view calls it each time the list appears, and
  /// AppShell each time what the wearer owns may have changed.
  ///
  /// A load shows what it read unless a newer one has answered, so an older
  /// answer never replaces a newer one, and whoever waited for a load finds
  /// the list read. Only the newest load can fail the list. A read that
  /// failed because its task was cancelled, as when the sheet closes, is not
  /// a failure to show.
  public func load() async {
    loads += 1
    let load = loads
    do {
      let read = try await library.decks()
      guard load > shownLoad else {
        return
      }

      shownLoad = load
      decks = read
      activeDeckID = read.first(where: \.isActive)?.id
      waitingDeckIDs.subtract(ownedDeckIDs)
      status = .ready
    } catch {
      guard load == loads, !Task.isCancelled else {
        return
      }

      Self.logger.error("The decks could not be listed: \(String(describing: error), privacy: .public)")
      shownLoad = load
      decks = []
      status = .failed
    }
  }

  /// The wearer taps the deck with identifier `id`, to make it active.
  /// Ignored for the active deck, and for one they do not own (IAP-8). The
  /// view answers it with ``completeChoice()``.
  public func requestChoice(of id: String) {
    guard decks.contains(where: { $0.id == id && $0.isOwned && !$0.isActive }) else {
      return
    }

    requested = id
    choicesAsked += 1
  }

  /// Makes the deck asked for active, if one was, and reads the list again.
  ///
  /// One call runs at a time, and it goes on until no choice is waiting, so
  /// the last deck tapped is the one that stays active, however fast the taps
  /// came. Closing the sheet cancels the task but not the choice.
  ///
  /// The library refuses a deck the wearer has stopped owning since the list
  /// was read. The list read next then shows it as not owned, which is what
  /// there is to say.
  public func completeChoice() async {
    guard !isChoosing else {
      return
    }

    isChoosing = true
    defer { isChoosing = false }
    while let id = requested {
      requested = nil
      do {
        try await library.choose(deck: id)
      } catch {
        Self.logger.error("A deck was not made active: \(String(describing: error), privacy: .public)")
      }
      await load()
    }
  }

  // MARK: Internal

  /// The library the decks are read and chosen in.
  let library: any DeckChoosing

  /// What sells the decks.
  let store: any DeckSelling

  /// The open deck's preview, once read.
  var preview: DeckPreview?

  /// Whether the open deck's preview could not be read.
  var previewFailed = false

  /// What is known of the open deck's price.
  var price = DeckPrice.finding

  /// The deck being bought, from the tap until the list has been read again.
  var buying: DeckProduct?

  /// What went wrong with the last purchase, and of which deck, until its
  /// page closes or a deck is bought again.
  var lastProblem: (deckID: String, problem: PurchaseProblem)?

  /// The line the last ending said, and the deck whose page was open to say
  /// it, or `nil` for the list.
  var lastEnding: (deckID: String?, line: SettingsCopy)?

  /// The decks whose purchase waits for approval: until they are owned, or
  /// Settings opens again. The store never says that a request was declined,
  /// so a wait with no other end would keep the deck from ever being bought.
  var waitingDeckIDs: Set<String> = []

  /// Whether ``completePurchase()`` is running.
  @ObservationIgnored var isPurchasing = false

  /// Tells a VoiceOver user how a restore ended.
  let announceRestore: @MainActor (RestoreAnnouncement) -> Void

  /// Whether ``completeRestore()`` is running.
  @ObservationIgnored var isRunningRestore = false

  // MARK: Private

  private static let logger = Logger(subsystem: "com.creekmasons.ChronoTarot", category: "DecksFeature")

  /// The deck last tapped, until its choice is written.
  @ObservationIgnored private var requested: String?

  /// Whether ``completeChoice()`` is running.
  @ObservationIgnored private var isChoosing = false

  /// How many loads have begun, so an older one can tell it was overtaken.
  @ObservationIgnored private var loads = 0

  /// The newest load whose answer the list has shown.
  @ObservationIgnored private var shownLoad = 0
}
