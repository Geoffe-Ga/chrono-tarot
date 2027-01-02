public import DrawService
public import Foundation
public import Observation
public import Settings
public import TarotCore

/// The Draw area's state: the deck, the card on show, and whether it was saved.
///
/// Draws go through the injected draw service, the one draw-then-save path
/// (docs/SPEC.md 9.2), so the feature never imports the deck library or the
/// journal (ARCH-1, ARCH-2). The service chooses the card with the draw
/// engine and saves it; the model shows what it reports.
///
/// Once a card is drawn the model turns it over (`phase`), waiting out the
/// reveal on the injected clock unless quick reveal is on, and holds the
/// sheet it presents as a value (`destination`, ARCH-11). See
/// DrawModel+Reveal.swift.
@MainActor
@Observable
public final class DrawModel {
  // MARK: Lifecycle

  /// Creates a model that draws through `service`, reads quick reveal and
  /// the scroll hint from `settings`, waits out each orb's morph on `clock`
  /// and each card's turn on `turnClock`, or on `clock` when none is given,
  /// and tells a VoiceOver user what went wrong through `announce`, which
  /// posts to VoiceOver unless a test records it instead. `now` and
  /// `calendar` say which day it is, for the card of the day and nothing
  /// else (ARCH-6).
  public init(
    service: any CardDrawing & DailyCardDrawing,
    settings: any SettingsStore,
    clock: any Clock<Duration>,
    now: @escaping @Sendable () -> Date,
    calendar: Calendar,
    turnClock: (any Clock<Duration>)? = nil,
    announce: @escaping @MainActor (DrawAnnouncement) -> Void = { $0.post() },
  ) {
    self.service = service
    self.settings = settings
    self.clock = clock
    self.turnClock = turnClock ?? clock
    self.now = now
    self.calendar = calendar
    self.announce = announce
  }

  // MARK: Public

  /// Whether the deck has loaded, and its name once it has.
  public private(set) var deckStatus = DeckStatus.loading

  /// The active deck's colours, as last loaded. `nil` until the deck loads.
  /// The screen shows ``shownTheme``.
  public private(set) var theme: DeckTheme?

  /// The card on show as its deck has it, or `nil` before the first draw. A
  /// card of the day is shown as the journal keeps it, in ``revealedCard``
  /// alone.
  public private(set) var revealed: ResolvedCard?

  /// What is known of today's card, which the control beside the gear shows
  /// (FR-DAY-3). See DrawModel+Daily.swift.
  public internal(set) var dailyStatus = DailyStatus.unknown

  /// Whether Draw says that the journal could not be read for the card of
  /// the day: from a tap it could not answer until the next request, or
  /// until the journal answers (FR-JRN-9).
  public internal(set) var showsDailyUnreadable = false

  /// How many taps on the card of the day the journal could not answer. The
  /// view plays the system's failure haptic each time it rises (UX-5).
  public internal(set) var dailyFailures = 0

  /// Whether the card on show reached the journal.
  public private(set) var saveStatus = SaveStatus.notDrawn

  /// How many draws the journal has saved since launch: raised once for
  /// each draw that was saved, never for one that was not. AppShell reloads
  /// the Journal each time it rises, so a draw saved after the wearer swiped
  /// to the Journal still shows up there (docs/SPEC.md 6.1).
  public private(set) var savedDraws = 0

  /// How many draws the journal failed to save since launch: raised once
  /// for each card shown that did not reach the journal. The view plays the
  /// system's failure haptic each time it rises, as the not-saved line
  /// appears (UX-5, FR-DRAW-4).
  public private(set) var unsavedDraws = 0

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

  /// Whether the wearer has put a revealed card away, by a swipe or
  /// VoiceOver's Back to Draw, which retires the hint that says how. It is
  /// remembered across launches (owner rulings on #29 and of 2027-01-02).
  public internal(set) var isScrollHintRetired = false

  /// How many draws have begun to show: raised once as the orb starts to
  /// become the drawn card, or the new card starts to turn over in the last
  /// one's place. The view plays `Haptics.draw` each time it rises (UX-5).
  /// It counts rather than holding the card, so a card drawn twice running
  /// still plays it twice (RNG-4). Quick reveal, and a draw that comes back
  /// in Always On, skip the ceremony and play only the reveal's haptic.
  public internal(set) var drawFeedback = 0

  /// How many cards have landed face up: raised once per draw as the reveal
  /// reaches `.revealed`, however it got there. The view plays
  /// `Haptics.reveal` each time it rises (UX-5).
  public internal(set) var revealFeedback = 0

  /// Whether the screen is dimmed in Always On, as the view last reported
  /// through `noteAlwaysOn(_:)`. A reveal then completes at once and the
  /// gradient freezes where it is (UX-6).
  public internal(set) var isAlwaysOn = false

  /// Whether the Draw area's page is the one on screen, as AppShell last
  /// reported through `noteOnScreen(_:)`. The app opens on Draw. Away from
  /// it the gradient holds still, since no one can see it move (re: #134).
  public internal(set) var isOnScreen = true

  /// The note editor presented over card detail, or `nil` for none
  /// (FR-DRAW-6). The editor is JournalFeature's, which AppShell hands to
  /// the view (ARCH-1, docs/adr/0026). The view's sheet writes `nil` here
  /// when the system dismisses it, which writes nothing (ARCH-11).
  public var noteEditor: NoteTarget?

  /// The journal entry the card on show was saved as, or `nil` if it was
  /// not saved, in which case it cannot take a note (FR-DRAW-6, FR-JRN-4).
  /// It is kept beside the card rather than in it, so a repeated card the
  /// same way up still shows as the same card (RNG-4).
  public internal(set) var revealedEntryID: UUID?

  /// The note of the card on show as last saved, or `nil` for none.
  public internal(set) var revealedNote: String?

  /// How many notes have been saved from Draw since launch. The view plays
  /// the success haptic each time it rises (UX-5), and AppShell reloads the
  /// Journal, so the note shows there too (docs/SPEC.md 6.1).
  public internal(set) var savedNotes = 0

  /// How many times entries have been deleted in the Journal since launch, as
  /// AppShell reports it. AppShell asks the journal about today again each
  /// time it rises, and a read of today's card that it rose during is made
  /// again (re: #242).
  public internal(set) var journalDeletes = 0

  /// Whether the card's art is open at the full width of the screen, over
  /// card detail. The detail page's sheet binds to it (ARCH-11).
  public var isArtOpen = false

  /// The colours on screen: the active deck's at the draw control, and while
  /// a card is on show those of the deck it was drawn from, so a change of
  /// deck changes nothing about it (docs/adr/0030). The accent tints the draw
  /// orb and the gradient lies behind it (DS-6).
  public var shownTheme: DeckTheme? {
    phase == .idle ? theme : revealedTheme ?? theme
  }

  /// The sheet presented over Draw, or `nil` for none. The view's sheet
  /// writes `nil` here when the system dismisses it (ARCH-11). The note
  /// editor and the art at full width live over card detail, so they go
  /// whenever detail does. A sheet opening or closing ends the scroll hint.
  public var destination: DrawDestination? {
    didSet {
      hint.restart()
      if case .cardDetail = destination {
        return
      }

      noteEditor = nil
      isArtOpen = false
    }
  }

  /// The name of the card on show, or `nil` before the first draw.
  public var revealedTitle: String? {
    revealedCard?.name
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
    let changes = deckChanges
    // Only the Retry's own load clears the flag. A reappearance load that
    // ends while a Retry still runs must leave Retry disabled, or a second
    // tap would read the deck again.
    defer {
      if retrying {
        isRetrying = false
      }
    }
    do {
      let manifest = try await service.activeDeck().manifest
      // Overtaken: the deck changed meanwhile, and the load that followed
      // the change answers for the new one.
      guard changes == deckChanges else {
        return
      }

      deckStatus = .ready(name: manifest.name)
      theme = manifest.theme
    } catch {
      if changes == deckChanges, noteDeckFailure(), retrying {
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

  /// The active deck is another one now, as AppShell reports it: the view's
  /// load task runs again, so the draw control shows the new deck's name and
  /// colours. The card on show stays as it was drawn, and the next draw comes
  /// from the new deck whether or not that load has ended, because the draw
  /// service asks for the active deck itself (FR-DECK-2, docs/adr/0030).
  public func activeDeckChanged() {
    deckChanges += 1
    deckLoadAttempt += 1
  }

  /// Asks for a draw. A request while a draw is in progress, or while the
  /// orb is still morphing or the last card still turning over, is ignored
  /// (FR-DRAW-7), and so is one after the deck failed to load (FR-DRAW-8).
  /// The view answers it with `completeRequestedDraw()`.
  public func requestDraw() {
    request(.card)
  }

  /// Draws, if a draw was asked for and none is already running: the
  /// service chooses a card from the deck and saves it, and the model
  /// reveals it. Quick reveal is read here, once per draw, so a change in
  /// Settings applies from the next draw and never to a card on show.
  ///
  /// A second call while a draw is in the service returns at once, so one
  /// activation draws one card however often it is completed (FR-DRAW-7).
  /// A deck that cannot be loaded reveals nothing, never a stand-in card,
  /// and `deckStatus` says why (FR-DRAW-8). If the journal cannot save the
  /// card, it stays on show and `saveStatus` says it was not saved
  /// (FR-DRAW-4, ARCH-9). A request for the card of the day is answered
  /// here too, in the same task and with the same guards.
  public func completeRequestedDraw() async {
    guard isDrawing, !inFlight else {
      return
    }

    inFlight = true
    // The journal holds every note saved until now, so what this request
    // reads from it is newer.
    notesSaved = [:]
    defer {
      inFlight = false
      isDrawing = false
    }
    let quickReveal = await settings.isOn(.quickReveal)
    // Only ever raised: a retirement this launch may not be written yet.
    if await settings.isOn(.scrollHintRetired) {
      isScrollHintRetired = true
    }
    switch wanted {
    case .card: await completeCard(quickly: quickReveal)
    case .drawDaily: await completeDailyDraw(quickly: quickReveal)
    case .showDaily: await completeDailyShow()
    }
  }

  /// Asks for a draw and completes it.
  public func draw() async {
    requestDraw()
    await completeRequestedDraw()
  }

  // MARK: Internal

  /// The scroll hint and the quiet it waits for. See DrawModel+Hint.swift.
  var hint = ScrollHint()

  /// Where quick reveal and the scroll hint's retirement are kept.
  let settings: any SettingsStore

  /// How many times the note editor has been opened, which numbers each
  /// opening, so a save closes only the editor that asked for it.
  @ObservationIgnored var editorsOpened = 0

  /// The notes saved, from Draw or in the Journal, since the last request
  /// began to run, by entry id, `nil` for one deleted. Showing today's card
  /// reads its note again, and that read may answer with the note as it was
  /// before (re: #233, #240).
  @ObservationIgnored var notesSaved: [UUID: String?] = [:]

  /// How many Retries were asked for, and changes of deck reported. The
  /// view's load task is keyed on it, so each restarts that one task, and a Retry never runs beside the
  /// load that Draw's appearance starts (ARCH-8).
  private(set) var deckLoadAttempt = 0

  /// The clock the orb's morph is waited out on: `ContinuousClock` in the
  /// app, one that answers at once in tests (docs/SPEC.md 9.3).
  let clock: any Clock<Duration>

  /// The clock the card's turn is waited out on: `ContinuousClock` in the
  /// app, unless a Debug launch holds the turn (QE-8), and one that answers
  /// at once in tests.
  let turnClock: any Clock<Duration>

  /// How many times the active deck has changed, so a load or a draw that
  /// began before a change can tell it was overtaken.
  @ObservationIgnored private(set) var deckChanges = 0

  /// How many times ``dailyStatus`` has been asked for or learnt, so a read
  /// that was overtaken changes nothing.
  @ObservationIgnored var dailyReads = 0

  /// The draw-then-save path, and the card of the day's.
  let service: any CardDrawing & DailyCardDrawing

  /// The time, for the card of the day.
  let now: @Sendable () -> Date

  /// The calendar whose zone says which day it is.
  let calendar: Calendar

  /// Tells a VoiceOver user what went wrong.
  let announce: @MainActor (DrawAnnouncement) -> Void

  /// Takes `new` as the wearer's request, unless a draw runs, a card is on
  /// its way (FR-DRAW-7) or the deck failed to load (FR-DRAW-8).
  func request(_ new: DrawRequest) {
    guard canDraw, !isDrawing, !phase.isUnderway else {
      return
    }

    wanted = new
    showsDailyUnreadable = false
    isDrawing = true
  }

  /// The deck named `name`, whose colours are `theme`, is loaded.
  func noteDeck(named name: String, theme colours: DeckTheme) {
    deckStatus = .ready(name: name)
    theme = colours
  }

  /// Puts `card`, just drawn, on show and starts its reveal: counted when it
  /// was saved, and said not to be when it was not (FR-DRAW-4).
  func reveal(_ card: ShownCard, saved: Bool, quickly: Bool) {
    put(card, saved: saved)
    if saved {
      savedDraws += 1
    }
    beginReveal(quickly: quickly)
    // Announced as the card starts to turn, the moment the not-saved line
    // appears over it (FR-DRAW-4).
    if !saved {
      unsavedDraws += 1
      announce(.notSaved)
    }
  }

  /// Puts `card`, drawn and saved before, on show face up. It is no draw and
  /// no reveal, so it plays neither's haptic and counts nothing.
  func showAtOnce(_ card: ShownCard) {
    put(card, saved: true)
    phase = .revealed
  }

  /// Marks the deck failed, unless the load failed because this task was
  /// cancelled, such as the view's task when Draw disappears mid-load: that
  /// is not the deck failing, so the status stays as it was. Returns whether
  /// it marked the deck failed.
  @discardableResult
  func noteDeckFailure() -> Bool {
    guard !Task.isCancelled else {
      return false
    }

    deckStatus = .failed
    return true
  }

  // MARK: Private

  /// The colours of the deck the card on show was drawn from.
  private var revealedTheme: DeckTheme?

  /// What ``isDrawing`` is answering.
  @ObservationIgnored private var wanted = DrawRequest.card

  /// Whether a draw is in the service now. `isDrawing` turns on when a draw
  /// is asked for, before it starts; this turns on when it starts, so a
  /// second completion cannot start another.
  @ObservationIgnored private var inFlight = false

  /// Makes `card` the card on show, closing any sheet over the last one.
  private func put(_ card: ShownCard, saved: Bool) {
    revealed = card.resolved
    revealedCard = card.detail
    revealedTheme = card.theme
    revealedEntryID = card.entryID
    revealedNote = card.note
    saveStatus = saved ? .saved : .notSaved
    destination = nil
    hint.noteNewCard()
  }

  /// Draws an ordinary card and reveals it.
  private func completeCard(quickly: Bool) async {
    let changes = deckChanges
    do {
      let draw = try await service.draw()
      // Unless the active deck changed while the card was being drawn: the
      // draw control then shows the new deck, not the card's.
      if changes == deckChanges {
        noteDeck(named: draw.deckName, theme: draw.theme)
      }
      let shown = ShownCard(
        detail: CardDetail(draw: draw),
        resolved: draw.card,
        theme: draw.theme,
        entryID: draw.entryID,
        note: nil,
      )
      reveal(shown, saved: draw.saved, quickly: quickly)
    } catch {
      noteDeckFailure()
    }
  }
}
