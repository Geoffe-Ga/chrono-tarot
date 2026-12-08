public import DrawService
public import Observation
public import TarotCore

/// The Draw area's state: the deck, the card on show, and whether it was saved.
///
/// Draws go through the injected draw service, the one draw-then-save path
/// (docs/SPEC.md 9.2), so the feature never imports the deck library or the
/// journal (ARCH-1, ARCH-2). The service chooses the card with the draw
/// engine and saves it; the model shows what it reports.
///
/// Once a card is drawn the model turns it over (`phase`), waiting out the
/// reveal on the injected clock, and holds the sheet it presents as a value
/// (`destination`, ARCH-11). See DrawModel+Reveal.swift.
@MainActor
@Observable
public final class DrawModel {
  // MARK: Lifecycle

  /// Creates a model that draws through `service`, waits out each reveal on
  /// `clock`, and tells a VoiceOver user what went wrong through `announce`,
  /// which posts to VoiceOver unless a test records it instead.
  public init(
    service: any CardDrawing,
    clock: any Clock<Duration>,
    announce: @escaping @MainActor (DrawAnnouncement) -> Void = { $0.post() },
  ) {
    self.service = service
    self.clock = clock
    self.announce = announce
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

  /// Whether a Retry of a deck that failed is loading it now. Retry is
  /// disabled meanwhile, so a second tap starts nothing (FR-DRAW-8).
  public private(set) var isRetrying = false

  /// Where the reveal of the card on show stands.
  public internal(set) var phase = RevealPhase.idle

  /// The card on show, as the reveal and card detail show it, or `nil`
  /// before the first draw.
  public internal(set) var revealedCard: CardDetail?

  /// Whether the wearer has swiped a revealed card away to draw again, which
  /// retires the hint that says how. Kept for the launch.
  public internal(set) var hasSwipedBack = false

  /// The sheet presented over Draw, or `nil` for none. The view's sheet
  /// writes `nil` here when the system dismisses it (ARCH-11).
  public var destination: DrawDestination?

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
  /// draw. The view calls it each time it appears and after each Retry, so
  /// entering Draw again or tapping Retry tries a deck that failed once
  /// more, and a success clears the failure. The deck library keeps a deck
  /// once it loads, so this reads no pack twice. A tap on Draw never
  /// reloads: see `requestDraw()`.
  ///
  /// A Retry that fails again is announced to VoiceOver; a failure found on
  /// entering Draw is not, because the failure screen already says it.
  public func loadDeck() async {
    let retrying = isRetrying
    // Only the Retry's own load clears the flag. A reappearance load that
    // ends while a Retry still runs must leave Retry disabled, or a second
    // tap would read the deck again.
    defer {
      if retrying {
        isRetrying = false
      }
    }
    do {
      deckStatus = try await .ready(name: service.activeDeck().manifest.name)
    } catch {
      if noteDeckFailure(), retrying {
        announce(.retryFailed)
      }
    }
  }

  /// Asks to load a deck that failed once more (FR-DRAW-8). It is ignored
  /// unless the deck has failed and no Retry is running, so a double tap
  /// fetches once. The view answers it by restarting its load task, which
  /// watches `deckLoadAttempt`.
  public func requestRetry() {
    guard deckStatus == .failed, !isRetrying else {
      return
    }

    isRetrying = true
    deckLoadAttempt += 1
  }

  /// Asks for a draw. A request while a draw is in progress, or while the
  /// last card is still turning over, is ignored (FR-DRAW-7), and so is one
  /// after the deck failed to load (FR-DRAW-8). The view answers it with
  /// `completeRequestedDraw()`.
  public func requestDraw() {
    guard canDraw, !isDrawing, phase != .revealing else {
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
      beginReveal(of: draw)
      // Announced as the card starts to turn, the moment the not-saved line
      // appears over it (FR-DRAW-4).
      if !draw.saved {
        announce(.notSaved)
      }
    } catch {
      noteDeckFailure()
    }
  }

  /// Asks for a draw and completes it.
  public func draw() async {
    requestDraw()
    await completeRequestedDraw()
  }

  // MARK: Internal

  /// How many Retries were asked for. The view's load task is keyed on it,
  /// so each Retry restarts that one task, and a Retry never runs beside the
  /// load that Draw's appearance starts (ARCH-8).
  private(set) var deckLoadAttempt = 0

  /// The clock the reveal is waited out on: `ContinuousClock` in the app,
  /// one that answers at once in tests (docs/SPEC.md 9.3).
  let clock: any Clock<Duration>

  // MARK: Private

  private let service: any CardDrawing
  private let announce: @MainActor (DrawAnnouncement) -> Void

  /// Whether a draw is in the service now. `isDrawing` turns on when a draw
  /// is asked for, before it starts; this turns on when it starts, so a
  /// second completion cannot start another.
  @ObservationIgnored private var inFlight = false

  /// Marks the deck failed, unless the load failed because this task was
  /// cancelled, such as the view's task when Draw disappears mid-load: that
  /// is not the deck failing, so the status stays as it was. Returns whether
  /// it marked the deck failed.
  @discardableResult
  private func noteDeckFailure() -> Bool {
    guard !Task.isCancelled else {
      return false
    }

    deckStatus = .failed
    return true
  }
}
