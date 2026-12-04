public import DrawService
public import Observation
public import TarotCore

/// The Draw area's state: the deck, the card on show, and whether it was saved.
///
/// Draws go through the injected draw service, the one draw-then-save path
/// (docs/SPEC.md 9.2), so the feature never imports the deck library or the
/// journal (ARCH-1, ARCH-2). The service chooses the card with the draw
/// engine and saves it; the model shows what it reports.
@MainActor
@Observable
public final class DrawModel {
  // MARK: Lifecycle

  /// Creates a model that draws through `service`.
  public init(service: any CardDrawing) {
    self.service = service
  }

  // MARK: Public

  /// Whether the deck has loaded, and its name once it has.
  public private(set) var deckStatus = DeckStatus.loading

  /// The card on show, or `nil` before the first draw.
  public private(set) var revealed: ResolvedCard?

  /// Whether the card on show reached the journal.
  public private(set) var saveStatus = SaveStatus.notDrawn

  /// Whether a draw has been asked for and has not finished.
  public private(set) var isDrawing = false

  /// The name of the card on show, or `nil` before the first draw.
  public var revealedTitle: String? {
    revealed?.name
  }

  /// Whether a draw can be asked for: always, unless the deck failed to load
  /// (FR-DRAW-8). While the deck is still loading a draw waits for it.
  public var canDraw: Bool {
    deckStatus != .failed
  }

  /// Loads the deck so its name, or its failure, shows before the first
  /// draw. The view calls it each time it appears, so entering Draw again
  /// tries a deck that failed once more, and a success clears the failure.
  /// The deck library keeps a deck once it loads, so this reads no pack
  /// twice. A tap never reloads: see `requestDraw()`.
  public func loadDeck() async {
    do {
      deckStatus = try await .ready(name: service.activeDeck().manifest.name)
    } catch {
      noteDeckFailure()
    }
  }

  /// Asks for a draw. A request while a draw is in progress is ignored
  /// (FR-DRAW-7), and so is one after the deck failed to load (FR-DRAW-8).
  /// The view answers it with `completeRequestedDraw()`.
  public func requestDraw() {
    guard canDraw, !isDrawing else {
      return
    }

    isDrawing = true
  }

  /// Draws, if a draw was asked for and none is already running: the
  /// service chooses a card from the deck and saves it, and the model
  /// reveals it.
  ///
  /// A second call while a draw is in the service returns at once, so one
  /// activation draws one card however often it is completed (FR-DRAW-7).
  /// A deck that cannot be loaded reveals nothing, never a stand-in card,
  /// and `deckStatus` says why (FR-DRAW-8). If the journal cannot save the
  /// card, it stays on show and `saveStatus` says it was not saved
  /// (FR-DRAW-4, ARCH-9).
  public func completeRequestedDraw() async {
    guard isDrawing, !inFlight else {
      return
    }

    inFlight = true
    defer {
      inFlight = false
      isDrawing = false
    }
    do {
      let draw = try await service.draw()
      deckStatus = .ready(name: draw.deckName)
      revealed = draw.card
      saveStatus = draw.saved ? .saved : .notSaved
    } catch {
      noteDeckFailure()
    }
  }

  /// Asks for a draw and completes it.
  public func draw() async {
    requestDraw()
    await completeRequestedDraw()
  }

  // MARK: Private

  private let service: any CardDrawing

  /// Whether a draw is in the service now. `isDrawing` turns on when a draw
  /// is asked for, before it starts; this turns on when it starts, so a
  /// second completion cannot start another.
  @ObservationIgnored private var inFlight = false

  /// Marks the deck failed, unless the load failed because this task was
  /// cancelled, such as the view's task when Draw disappears mid-load: that
  /// is not the deck failing, so the status stays as it was.
  private func noteDeckFailure() {
    if !Task.isCancelled {
      deckStatus = .failed
    }
  }
}
