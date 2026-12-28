public import AppIntents
public import DeckLibrary
public import DecksFeature
public import DeckStore
public import DrawFeature
import DrawService
public import Foundation
public import Journal
public import JournalFeature
public import ReferenceFeature
public import Settings
import Widgets

/// Builds every long-lived object once and hands each to what needs it (ARCH-5).
///
/// The app makes one with `live()`; tests pass a seeded generator, fixture
/// decks, a journal in memory, clocks that answer at once, sequential entry
/// ids, a fixed zone and a fixed `now`. The draw service saves to the same journal store the Journal area
/// lists, which is how a draw reaches the Journal area without either
/// feature knowing the other (ARCH-1). The one deck library is
/// built here and shared by the draw service and Reference, so every pack is
/// read once per launch (docs/SPEC.md 2.3), and both show the same active
/// deck. Reference gets it only as read-only browsing, so it can never write
/// the journal (FR-REF-7, docs/adr/0021), and the Journal gets it only as a
/// lookup of decks by id, for its rows' thumbnails (docs/adr/0025). The
/// Decks list gets it as the catalog and the choice of the active deck
/// (docs/adr/0030), and the provider of entitlements only as what sells them
/// (docs/adr/0035).
///
/// The one settings store is shared too: the Settings screen writes it, and
/// the draw service and Draw read it on every draw. Reference gets it only as
/// a store of lists, for the cards last viewed, so it can never read a switch
/// such as reversals (docs/adr/0022).
@MainActor
public final class CompositionRoot {
  // MARK: Lifecycle

  /// Builds the app's objects around `generator`, the decks in `deckSource`,
  /// `entitlements`, which says which of them the wearer has bought,
  /// `journal`, `settings`, `clock`, which the orb's morph is waited out on,
  /// `turnClock`, which the card's turn is waited out on, `makeID`, which
  /// names each journal entry, `timeZone`, which each entry records, `now`,
  /// `calendar`, which the Journal reads dates through and whose zone says
  /// which day it is for the card of the day (ARCH-6), and `dayChanges`,
  /// which calls back each time that day may have become another one, for as
  /// long as it runs. By default nothing says so, and only a change of page
  /// asks the journal again. `reloadWidgets` has the card-of-the-day widget
  /// read the journal again; by default there is no widget
  /// (docs/adr/0033). `version` is the app's, which About shows; by default
  /// it is not known, and About leaves it out.
  public init(
    generator: any RandomNumberGenerator & Sendable,
    deckSource: any DeckSource,
    entitlements: any EntitlementProvider,
    journal saved: any JournalStore,
    settings: any SettingsStore & ListSettingsStore & ChoiceSettingsStore,
    clock: any Clock<Duration>,
    turnClock: any Clock<Duration>,
    makeID: @escaping @Sendable () -> UUID,
    timeZone: @escaping @Sendable () -> TimeZone,
    now: @escaping @Sendable () -> Date,
    calendar: Calendar,
    dayChanges: @escaping FollowDays = { _ in
      // Nothing to follow.
    },
    reloadWidgets: @escaping @Sendable () -> Void = {
      // No widget to reload.
    },
    version: String? = nil,
  ) {
    let store = WidgetReloadingJournalStore(wrapping: saved, reload: reloadWidgets)
    let library = DeckLibrary(source: deckSource, choices: settings, entitlements: entitlements)
    let service = LibraryDrawService(
      library: library,
      journal: store,
      generator: generator,
      settings: settings,
      makeID: makeID,
      timeZone: timeZone,
      now: now,
    )
    self.navigation = RootModel()
    let drawing = DrawModel(
      service: service,
      settings: settings,
      clock: clock,
      now: now,
      calendar: calendar,
      turnClock: turnClock,
    )
    self.draw = drawing
    self.reference = ReferenceModel(library: library, recents: settings)
    self.journal = JournalModel(
      store: store,
      decks: library,
      calendar: calendar,
      onNoteSaved: { drawing.noteSavedInJournal($0.note, forEntry: $0.id) },
      onDeleted: drawing.entriesDeletedInJournal,
    )
    self.settings = SettingsModel(store: settings)
    self.decks = DecksModel(library: library, store: entitlements)
    self.about = AboutModel(version: version, library: library)
    self.lostDeck = LostDeckNotice(library: library, store: settings)
    self.entitlements = entitlements
    self.intents = IntentDraws(service: service)
    self.lookups = IntentLookups(decks: library)
    self.journalStore = store
    self.dayChanges = dayChanges
    self.reloadWidgets = reloadWidgets
  }

  // MARK: Public

  /// Follows the wearer's local day: calls back each time it may have become
  /// another one, until the task it runs in is cancelled.
  public typealias FollowDays = @Sendable (@escaping @Sendable () async -> Void) async -> Void

  /// Which area is on screen.
  public let navigation: RootModel

  /// The Draw area's model.
  public let draw: DrawModel

  /// The Reference area's model.
  public let reference: ReferenceModel

  /// The Journal area's model.
  public let journal: JournalModel

  /// The Settings screen's model, which Draw presents from its gear.
  public let settings: SettingsModel

  /// The Decks list's model, which the Settings screen shows.
  public let decks: DecksModel

  /// About's model, which the Settings screen shows.
  public let about: AboutModel

  /// What the Journal reloads on: the page on screen, the draws saved from
  /// Draw and by an intent, the notes saved from Draw, and the decks the
  /// wearer owns. The root view keys the Journal's load task on it (ARCH-8).
  public var journalReloadKey: JournalReload {
    JournalReload(
      area: navigation.selectedArea,
      saves: draw.savedDraws,
      intentSaves: intents.savedDraws,
      notes: draw.savedNotes,
      ownedDeckIDs: decks.ownedDeckIDs,
    )
  }

  /// What the page reactions run on: the page on screen, Reference's
  /// Retries, the active deck, the decks owned and the deletes in the Journal.
  /// The root view keys one task on it, which calls ``pageChanged()``
  /// (ARCH-8).
  public var pageKey: PageChange {
    PageChange(
      area: navigation.selectedArea,
      referenceAttempt: reference.loadAttempt,
      activeDeckID: decks.activeDeckID,
      ownedDeckIDs: decks.ownedDeckIDs,
      journalDeletes: draw.journalDeletes,
    )
  }

  /// What the App Shortcuts' card names are refreshed on: whether Draw has
  /// read its deck, and which deck is active. The app keys its call of
  /// ``refreshShortcuts(with:)`` on it.
  public var shortcutsKey: ShortcutsRefresh {
    let deckRead =
      if case .ready = draw.deckStatus {
        true
      } else {
        false
      }
    return ShortcutsRefresh(deckRead: deckRead, activeDeckID: decks.activeDeckID)
  }

  /// Registers this root's draws and lookups, and what a press of the draw
  /// control asks, with `manager`, where the App Intents find them. The app
  /// calls it once, as it starts and before any scene, because the system may
  /// run an intent as soon as the app has launched. So an intent reads the
  /// root's one deck library and draws into its one journal store, and never
  /// opens a second (docs/adr/0029).
  public func registerIntents(with manager: AppDependencyManager) {
    let draws = intents
    let found = lookups
    manager.add(dependency: draws)
    manager.add(dependency: found)
    // A press of the draw control runs in this process too, and asks Draw
    // for its ordinary draw (docs/adr/0034).
    let requests = DrawControlRequests { self.drawFromControl() }
    manager.add(dependency: requests)
  }

  /// Runs `update`, which tells the system that the cards a phrase can name
  /// may have changed, as Apple asks of an app each time they do
  /// (docs/adr/0031). The system then reads every card's name from the deck,
  /// so this waits until Draw has read it: a failure meant for Draw's first
  /// read, such as the UI tests' failing deck source (QE-8), is never used up
  /// here.
  public func refreshShortcuts(with update: () -> Void) {
    guard shortcutsKey.deckRead else {
      return
    }

    update()
  }

  /// The note editor Draw presents over card detail for `target`: the
  /// Journal area's editor, writing to the one journal store, which hands
  /// the note it saved to `saved` (FR-DRAW-6, FR-JRN-4). Draw cannot import
  /// the journal, so its editor is built here (ARCH-1, docs/adr/0026).
  public func noteEditor(
    for target: NoteTarget,
    saved: @escaping @MainActor (String?) -> Void,
  ) -> NoteEditorModel {
    NoteEditorModel(store: journalStore, entryID: target.entryID, note: target.note) { entry in
      saved(entry.note)
    }
  }

  /// Reloads the Journal, which the root view does at launch, on every
  /// change of page and on every draw saved (docs/SPEC.md 6.1).
  ///
  /// Only while its page is on screen does the Journal read every entry it
  /// has loaded again; behind another page it reads its newest page alone
  /// (re: #182). It looks up its rows' decks only on screen too, so a
  /// failure meant for Draw's first read of the decks, such as the UI
  /// tests' failing deck source (QE-8), is never used up by a Journal the
  /// wearer has not opened, as with Reference in ``pageChanged()``.
  ///
  /// The art of a deck the wearer does not own is dropped first, on screen or
  /// off, so none of it shows until the list is read (docs/adr/0035).
  public func reloadJournal() async {
    if decks.status == .ready {
      journal.keepArt(ofDecks: decks.ownedDeckIDs)
    }
    guard navigation.selectedArea == .journal else {
      await journal.loadNewest()
      return
    }

    await journal.load()
  }

  /// Reads the Decks list again each time what the wearer owns may have
  /// changed, for as long as the root view's task runs (ARCH-8). If that
  /// changes what is owned or which deck is active, ``pageKey`` and
  /// ``journalReloadKey`` change with it, and the page on screen reads again.
  /// Nobody is told what is owned: the deck library asks on every read
  /// (docs/adr/0030, docs/adr/0035).
  ///
  /// Beside it the provider takes what arrives from the store, such as an
  /// approval or a refund, for as long. The stream is opened first, so
  /// nothing the store hands over is told to nobody (docs/adr/0037).
  public func followEntitlements() async {
    let changes = await entitlements.changes()
    async let listening: Void = entitlements.listen()
    for await _ in changes {
      await decks.load()
    }
    await listening
  }

  /// Has Draw ask the journal again whether today has a card each time the
  /// day may have become another one, for as long as the root view's task
  /// runs (ARCH-8), so a day that turns while Draw shows brings back the
  /// invitation. It reads and never draws (FR-DAY-3). The widget is reloaded
  /// too: a new zone or clock may move the end of today's card, which its
  /// timeline worked out for the old one (docs/adr/0033).
  public func followDays() async {
    await dayChanges { [draw, reloadWidgets] in
      reloadWidgets()
      await draw.refreshCardOfTheDay()
    }
  }

  /// Has Draw ask the journal again whether today has a card as the app
  /// becomes active, since a day that turned while it was suspended may not
  /// have been told to it (docs/adr/0032). It reads and never draws
  /// (FR-DAY-3). The widget is reloaded for the same reason, and because the
  /// app, once open, may have made or migrated a journal the widget could not
  /// read.
  public func activityChanged(isActive: Bool) async {
    guard isActive else {
      return
    }

    reloadWidgets()
    await draw.refreshCardOfTheDay()
  }

  /// Everything a change of page does, in one place the root view calls at
  /// launch, on every change of page, on each Retry of Reference, when the
  /// active deck or what the wearer owns changes, and when a delete in the
  /// Journal lands:
  ///
  /// - Draw and Reference are told of a new active deck, once, so both show
  ///   it (FR-DECK-2). The first time the Decks list is read counts as one:
  ///   what they show then is read again, which changes nothing unless their
  ///   first read had failed.
  /// - Draw then reads the deck, whichever page is on screen, because every
  ///   area wears its look (docs/adr/0040): Draw's own view may not run its
  ///   load while another page covers it. So it does on another page before it
  ///   has read any, as when a widget's link opens the Journal. This is
  ///   Draw's own read, so a failure meant for it still shows there.
  /// - Draw is told whether its page is on screen, so its gradient freezes
  ///   while another page shows (re: #134).
  /// - Coming back on screen, Draw reads the note of the card it shows as
  ///   the journal holds it, so a note edited in the Journal meanwhile shows
  ///   there, and Draw's editor opens on it (re: PR #198 review).
  /// - Coming on screen, or on screen when a delete lands, Draw asks the
  ///   journal whether today has a card, so a card of the day deleted in the
  ///   Journal is invited again. It never draws one (FR-DAY-3,
  ///   docs/adr/0032).
  /// - Reference loads its deck, and the previews of the decks the wearer
  ///   does not own (docs/adr/0035), if, and only if, its page is on screen. A
  ///   page the wearer has not opened never reads the deck, so a failure
  ///   meant for Draw's first read, such as the UI tests' failing deck
  ///   source (QE-8), is never used up by Reference.
  public func pageChanged() async {
    let isNewDeck = toldDeckID != decks.activeDeckID
    if isNewDeck {
      toldDeckID = decks.activeDeckID
      draw.activeDeckChanged()
      reference.activeDeckChanged()
    }
    draw.noteOnScreen(navigation.selectedArea == .draw)
    if isNewDeck || (navigation.selectedArea != .draw && draw.deckStatus == .loading) {
      await draw.loadDeck()
      // Cut short: the page's next task does all of this again, and asking
      // the store once more now would have the Decks list read once too often.
      guard !Task.isCancelled else {
        return
      }
    }
    if navigation.selectedArea == .draw {
      await readDrawnNote()
      await draw.refreshCardOfTheDay()
    }
    guard navigation.selectedArea == .reference else {
      return
    }

    await reference.load()
  }

  // MARK: Internal

  /// Which lost deck the wearer has still to be told of.
  let lostDeck: LostDeckNotice

  /// The draws the App Intents make, through the same draw service as Draw.
  let intents: IntentDraws

  /// The card lookups the App Intents make, in the same deck library as
  /// Reference.
  let lookups: IntentLookups

  /// The one journal store: the draw service saves to it, the Journal lists
  /// it, the note editor Draw presents writes to it, and a widget's link
  /// finds its card in it.
  let journalStore: any JournalStore

  #if DEBUG
  /// Whether the root turns Reduce Motion on for every view below it, which
  /// a Debug build does when a UI test launched it with
  /// `-ChronoTarotUITestReduceMotion` (QE-8). Only `live()` reads the launch
  /// arguments and sets it (ARCH-6); a root built by hand leaves Reduce
  /// Motion to the wearer. Release has no such property.
  var reducesMotion = false
  #endif

  /// How many notes have been saved since launch, from Draw and in the
  /// Journal. A read of an entry during which it rose may have answered with
  /// the note as it was before.
  var noteSaves: Int {
    draw.savedNotes + journal.noteSaves
  }

  // MARK: Private

  /// Says when the wearer's local day may have become another one.
  private let dayChanges: FollowDays

  /// Has the card-of-the-day widget read the journal again.
  private let reloadWidgets: @Sendable () -> Void

  /// Which decks the wearer has bought.
  private let entitlements: any EntitlementProvider

  /// The active deck Draw and Reference were last told of.
  private var toldDeckID: String?

  /// Reads the note of the card Draw shows, if it was saved, and hands it
  /// to Draw. A save that lands during the read, from Draw's own editor or
  /// the Journal's, is newer than what the read answers and was handed to
  /// Draw as it landed, so the read then changes nothing (re: #199, #240).
  /// Nor does a read whose task was cancelled, as a change of page does: the
  /// note may have been edited in the Journal since, and a newer read shown
  /// it (re: #233). A read that fails leaves Draw showing what it last knew;
  /// the editor reads the note again as it opens, and its save reports any
  /// failure (FR-JRN-9).
  private func readDrawnNote() async {
    guard let id = draw.revealedEntryID else {
      return
    }

    let savesBefore = noteSaves
    do {
      let held = try await journalStore.holding([id])
      guard !Task.isCancelled, noteSaves == savesBefore else {
        return
      }

      draw.noteRead(held.first?.note, forEntry: id)
    } catch {
      // A read, not a write: Draw keeps the note it last showed.
    }
  }
}
