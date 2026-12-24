public import DeckLibrary
public import Observation
import os

/// The Decks list's state: every deck in the catalog, which the wearer owns,
/// and which is active (FR-DECK-1, FR-DECK-2, docs/adr/0030).
///
/// It reads and chooses through ``DeckChoosing``, which decides both: this
/// model keeps only what the list shows. A choice is written from the view's
/// task (ARCH-8), and the list is then read again, so what it marks active is
/// what Draw, Reference and the intents use, never what was tapped.
@MainActor
@Observable
public final class DecksModel {
  // MARK: Lifecycle

  /// A model over `library`. Nothing is read until ``load()``.
  public init(library: any DeckChoosing) {
    self.library = library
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

  /// Reads the catalog. The view calls it each time the list appears, and
  /// AppShell each time what the wearer owns may have changed.
  ///
  /// Only the newest load shows what it read, so an older answer never
  /// replaces a newer one. A read that failed because its task was cancelled,
  /// as when the sheet closes, is not a failure to show.
  public func load() async {
    loads += 1
    let load = loads
    do {
      let read = try await library.decks()
      guard load == loads else {
        return
      }

      decks = read
      activeDeckID = read.first(where: \.isActive)?.id
      status = .ready
    } catch {
      guard load == loads, !Task.isCancelled else {
        return
      }

      Self.logger.error("The decks could not be listed: \(String(describing: error), privacy: .public)")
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

  // MARK: Private

  private static let logger = Logger(subsystem: "com.creekmasons.ChronoTarot", category: "DecksFeature")

  private let library: any DeckChoosing

  /// The deck last tapped, until its choice is written.
  @ObservationIgnored private var requested: String?

  /// Whether ``completeChoice()`` is running.
  @ObservationIgnored private var isChoosing = false

  /// How many loads have begun, so an older one can tell it was overtaken.
  @ObservationIgnored private var loads = 0
}
