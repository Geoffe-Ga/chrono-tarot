public import DeckLibrary
public import Foundation
public import Journal
public import Observation

// MARK: - JournalModel

/// The Journal area's state: the saved draws loaded so far, newest first and
/// grouped by day, and the thumbnails their rows show (FR-JRN-1).
///
/// The journal loads in pages (FR-JRN-2). The first load reads one page; the
/// view reports each row that appears, and when one of the last loaded rows
/// does, the model asks for the next page, which the view's page task then
/// loads (ARCH-12). A reload reads as many entries as are already loaded, so
/// a draw saved since shows at the top and the wearer keeps their place.
/// While another page of the app is on screen, ``loadNewest()`` reads one
/// page alone instead, and keeps the older entries loaded (re: #182).
///
/// Tapping an entry pushes its detail onto ``path``, a plain value the view's
/// stack is bound to, so the system's Back clears it (ARCH-11). Detail shows
/// the entry's own snapshot at once, and looks up only its art, through the
/// same deck lookup (FR-JRN-3, FR-JRN-10, docs/adr/0025). Opening detail
/// reads no page of the journal.
@MainActor
@Observable
public final class JournalModel {
  // MARK: Lifecycle

  /// Creates a model that lists the draws in `store`, finds their
  /// thumbnails in `decks`, and dates them through `calendar`. It and its
  /// note editors tell a VoiceOver user what went wrong through `announce`,
  /// which posts to VoiceOver unless a test records it instead. Each entry
  /// whose note is saved here is handed to `onNoteSaved`, so that another
  /// area showing the same card can show the note too, and `onDeleted` is
  /// called after each delete the store has done, so that another area can
  /// tell that what it read before may be gone.
  public init(
    store: any JournalStore,
    decks: any DeckLookup,
    calendar: Calendar,
    announce: @escaping @MainActor (JournalAnnouncement) -> Void = { $0.post() },
    onNoteSaved: @escaping @MainActor (JournalEntry) -> Void = { _ in
      // No other area shows the entry.
    },
    onDeleted: @escaping @MainActor () -> Void = {
      // No other area shows an entry.
    },
  ) {
    self.store = store
    self.decks = decks
    self.calendar = calendar
    self.announce = announce
    self.onNoteSaved = onNoteSaved
    self.onDeleted = onDeleted
  }

  // MARK: Public

  /// How many entries a page holds.
  public static let pageSize = 50

  /// How near the end of the loaded entries a row must be, counted in rows,
  /// for its appearing to ask for the next page.
  public static let prefetchCount = 10

  /// The loaded draws, newest first. Empty until the first `load()`.
  public private(set) var entries: [JournalEntry] = []

  /// The loaded draws grouped by the day each was drawn on, in its own zone,
  /// newest day first.
  public private(set) var days: [JournalDay] = []

  /// Whether the journal may hold entries older than those loaded: the last
  /// page read was full.
  public private(set) var hasMore = false

  /// Why the last reload failed, or `nil` if it worked, so the view can say
  /// so (ARCH-9): that the journal could not be opened, or could not be
  /// read. The entries already loaded stay shown.
  public private(set) var loadFailure: JournalError?

  /// How many writes have failed: a delete, the count before Delete All, or
  /// the read for Select All. The view plays the system's failure haptic each time it rises,
  /// beside the line saying what failed (UX-5, FR-JRN-9).
  public internal(set) var writeFailures = 0

  /// Whether the last page of older entries failed to read, so the view can
  /// say so at the end of the list, where the wearer is (ARCH-9). The next
  /// of the last rows to appear asks for the page again.
  public private(set) var pageFailed = false

  /// The page the view should load next, named by its offset, or `nil` when
  /// none is wanted. The view keys its page task on it, so each page is
  /// asked for once.
  public private(set) var pageRequest: Int?

  /// The calendar every date in the Journal is read through.
  public let calendar: Calendar

  /// The note editor presented over an entry's detail, or `nil` for none
  /// (FR-JRN-4). The view's sheet writes `nil` here when the system
  /// dismisses it, which drops the draft and writes nothing (ARCH-11).
  public var noteEditor: NoteEditorModel?

  /// How many notes have been saved from the Journal. The view plays the
  /// success haptic each time it rises (UX-5).
  public internal(set) var noteSaves = 0

  /// Whether the Journal is choosing entries to delete (FR-JRN-6).
  public internal(set) var isSelecting = false

  /// The entries chosen for deleting, empty when the Journal is not
  /// choosing.
  public internal(set) var selection: Set<UUID> = []

  /// The delete waiting for the wearer to confirm it, or `nil` for none
  /// (FR-JRN-6, FR-JRN-7). The view's dialog derives from it, and a
  /// dismissal cancels it (ARCH-11).
  public internal(set) var confirmation: JournalConfirmation?

  /// Why the last delete failed, or `nil`, so the view can say so (ARCH-9,
  /// FR-JRN-9). Asking for another delete, or a load that works, clears it.
  public internal(set) var deleteFailure: JournalError?

  /// The write that failed with ``deleteFailure``, or `nil`, so the line
  /// names what failed: a count, a read for Select All, or a delete, and which
  /// entries.
  public internal(set) var failedWrite: JournalWrite?

  /// The write asked for and not yet finished, or `nil`.
  public internal(set) var write: JournalWrite?

  /// How many writes have been asked for. The view keys the task that runs
  /// each one on it (ARCH-8).
  public internal(set) var writeNumber = 0

  /// The pages pushed past the list, which the view's stack is bound to
  /// (ARCH-11). Art found for a detail no longer on it is forgotten, and art
  /// open at full width goes with its page.
  public var path: [JournalRoute] = [] {
    didSet {
      detailArt = detailArt.filter { path.contains(.entry($0.key)) }
      opened = opened.filter { path.contains(.entry($0.key)) }
      // An editor whose entry's detail has gone, such as one popped because
      // its entry was deleted, goes with it, writing nothing.
      if let editor = noteEditor, !path.contains(.entry(editor.entryID)) {
        noteEditor = nil
      }
      if artOpenOn != path.last {
        artOpenOn = nil
      }
    }
  }

  /// Opens `entry`'s detail, unless it is already the page on top.
  ///
  /// It is shown as given. One read outside this model, for a widget's link,
  /// must hold every note saved until now, on Draw or here: the composition
  /// root reads it again if a note was saved meanwhile. The notes kept here
  /// against this model's own reads may be older than one since saved on Draw
  /// (re: #242).
  public func open(_ entry: JournalEntry) {
    let route = JournalRoute.entry(entry.id)
    opened[entry.id] = entry
    guard path.last != route else {
      return
    }

    path.append(route)
  }

  /// Looks up the art of the entry with `id` for its detail: the card's
  /// full image in its deck, the deck's aspect ratio and its colours. The
  /// view's detail page runs it in a task of its own (ARCH-8).
  ///
  /// It does nothing for an entry that is not loaded, whose detail is not
  /// on the path, or whose art is already found. Art that answers after its
  /// detail was closed, or after its task was cancelled, changes nothing.
  public func findArt(forDetail id: UUID) async {
    guard detailArt[id] == nil, path.contains(.entry(id)), let entry = entry(id) else {
      return
    }

    let found = await decks.detailArt(of: entry)
    guard !Task.isCancelled, path.contains(.entry(id)) else {
      return
    }

    detailArt[id] = found
  }

  /// Reads the journal again from the newest entry: one page, or as many
  /// entries as are loaded, whichever is more. Call it whenever the Journal
  /// comes on screen, or may have become stale while it is, such as when a
  /// draw is saved, so a draw saved since the last load shows up
  /// (docs/SPEC.md 6.1). Off screen, call ``loadNewest()``.
  ///
  /// When `findingArt`, each deck the entries come from is looked up again.
  /// Otherwise no deck is read: the decks already found are kept, and rows
  /// of any other deck show a placeholder until a load that finds art. The
  /// composition root finds art only while the Journal's page is on screen,
  /// so a page the wearer has not opened never reads the decks.
  ///
  /// A load whose task was cancelled, or that a newer load started after,
  /// changes nothing when its read answers: a store need not answer reads in
  /// the order they were made, and an older answer must not replace a newer.
  ///
  /// A page asked for while the load runs is read once it has finished.
  public func load(findingArt: Bool = true) async {
    await reload(max(entries.count, Self.pageSize), findingArt: findingArt, keepingOlder: false)
    await loadPendingPage()
  }

  /// Reads the newest page alone, and keeps the older entries loaded after
  /// it as they are: what the Journal does in place of ``load(findingArt:)``
  /// while another page of the app is on screen, so a change of page or a
  /// save there costs one page however far the wearer has scrolled (re:
  /// #182). A draw saved meanwhile is at the top before the Journal is next
  /// seen, and the wearer comes back to the place they left. The load as it
  /// comes back on screen then reads the older entries again.
  ///
  /// It reads no deck, and gives way to a newer load, as a load does. An
  /// open detail past the page is still checked, by reading its entry alone.
  public func loadNewest() async {
    await reload(Self.pageSize, findingArt: false, keepingOlder: true)
    await loadPendingPage()
  }

  /// Adds the next page after the entries loaded. It does nothing when
  /// nothing remains, and a page that a newer load overtook, or whose task
  /// was cancelled, adds nothing. An entry already shown is not shown twice,
  /// which a draw saved between two pages would otherwise cause.
  ///
  /// A page asked for while another read runs is not read beside it: it is
  /// read once that read has finished, if it is still the next page.
  ///
  /// A page that cannot be read is reported, and is no longer asked for, so
  /// a row appearing later asks for it again.
  public func loadMore() async {
    guard hasMore else {
      return
    }
    guard running == 0 else {
      pendingPage = entries.count
      return
    }

    await readNextPage()
    await loadPendingPage()
  }

  /// Notes that `entry`'s row appeared. If it is one of the last
  /// ``prefetchCount`` loaded and more may remain, the next page is
  /// requested.
  public func rowAppeared(_ entry: JournalEntry) {
    guard hasMore, entries.suffix(Self.prefetchCount).contains(where: { $0.id == entry.id }) else {
      return
    }

    pageRequest = entries.count
  }

  /// Loads the page requested, if it is still the next one to load.
  public func loadRequestedPage() async {
    guard pageRequest == entries.count else {
      return
    }

    await loadMore()
  }

  // MARK: Internal

  /// Every entry the journal held when Select All was last answered, less those
  /// since deleted, or empty if it has not been answered since the Journal
  /// began choosing. It tells whether the pages not loaded are all chosen.
  var everyID: Set<UUID> = []

  /// How many times the wearer has changed what is chosen, so an answer to
  /// Select All can tell that the choice has changed since it was asked for.
  @ObservationIgnored var choices = 0

  /// The latest write to fail of those ``failedWrite`` joins, or `nil`: the
  /// one the list scrolls to.
  var lastFailedWrite: JournalWrite?

  let store: any JournalStore

  /// The art of each deck the loaded entries come from, by deck id.
  var art: [String: DeckArt] = [:]

  /// How a failed delete, and the note editors, announce a failure.
  let announce: @MainActor (JournalAnnouncement) -> Void

  /// Hands on each entry whose note was saved here.
  let onNoteSaved: @MainActor (JournalEntry) -> Void

  /// Says that the store has deleted entries.
  let onDeleted: @MainActor () -> Void

  /// The entry page whose art is open at the full width of the screen, or
  /// `nil` for none (ARCH-11). See JournalModel+Art.swift.
  var artOpenOn: JournalRoute?

  /// The art found for each detail on the path, by entry id.
  var detailArt: [UUID: JournalEntryArt] = [:]

  /// Each entry whose detail is on the path, as it was opened or last
  /// saved, so a detail stays readable when a reload's window no longer
  /// reaches its entry.
  var opened: [UUID: JournalEntry] = [:]

  /// How many note editors have been opened, which numbers each one, so a
  /// save closes only the editor that asked for it.
  @ObservationIgnored var editorsOpened = 0

  /// Each entry whose note was saved since the last read began, as saved, by
  /// id. That read may answer with the note as it was before
  /// (``keepingSavedNotes(_:)``).
  @ObservationIgnored var notesSaved: [UUID: JournalEntry] = [:]

  /// Whether a delete is in the store now, so a second completion cannot
  /// start another.
  @ObservationIgnored var writing = false

  /// Whether the last write has finished and the reload after it runs.
  @ObservationIgnored var isReloading = false

  /// The writes asked for while another ran, in the order asked, each run
  /// in its turn.
  @ObservationIgnored var waiting: [JournalWrite] = []

  /// Whether a write among those running now has failed, so neither a later
  /// one that works nor a load hides it.
  @ObservationIgnored var keepsFailure = false

  /// How many times the entries have been grouped by day. Tests read it to
  /// prove a reload that finds nothing new groups nothing (re: #182).
  @ObservationIgnored private(set) var groupings = 0

  /// The loaded entry with `id`, or the one whose detail was opened with
  /// it, or `nil`.
  func entry(_ id: UUID) -> JournalEntry? {
    entries.first { $0.id == id } ?? opened[id]
  }

  /// Makes every read already started stale, so none of them changes what
  /// is shown when it answers: a read that began before a delete must not
  /// bring back what the delete removed.
  func overtakeReads() {
    latestLoad += 1
  }

  /// Whether the read numbered `load` may change what is shown: its task
  /// was not cancelled, and no newer read has started.
  func isCurrent(_ load: Int) -> Bool {
    !Task.isCancelled && load == latestLoad
  }

  /// Lists `loaded`, newest first, grouped by day. Entries already listed
  /// so are left alone, since grouping thousands is not free.
  func list(_ loaded: [JournalEntry]) {
    guard loaded != entries else {
      return
    }

    entries = loaded
    days = JournalDay.group(loaded, calendar: calendar)
    groupings += 1
  }

  // MARK: Private

  private let decks: any DeckLookup

  /// The number of the last read started, so an older read can tell it was
  /// overtaken.
  @ObservationIgnored private var latestLoad = 0

  /// How many reads are running.
  @ObservationIgnored private var running = 0

  /// The offset of a page asked for while a read was running, to be read
  /// once no read runs.
  @ObservationIgnored private var pendingPage: Int?
}

// MARK: - Reading

private extension JournalModel {
  /// Reads the newest `count` entries again (``load(findingArt:)``), and
  /// when `keepingOlder`, lists the older ones loaded after them
  /// (``loadNewest()``).
  func reload(_ count: Int, findingArt: Bool, keepingOlder: Bool) async {
    let load = begin()
    defer { running -= 1 }
    switch await read(from: 0, limit: count) {
    case let .success(page):
      let found = findingArt ? await art(for: page, known: [:]) : art
      guard isCurrent(load) else {
        return
      }

      let isFull = page.count == count
      let older = keepingOlder && isFull ? entriesFollowing(page) : []
      show(page + older, art: found, full: isFull && (older.isEmpty || hasMore))
      await checkDetails(after: load, notIn: page)
      await checkSelection(after: load, in: page)

    case let .failure(error):
      guard isCurrent(load) else {
        return
      }

      loadFailure = error
    }
    pageRequest = nil
  }

  /// Reads the page after the entries loaded (``loadMore()``).
  func readNextPage() async {
    let load = begin()
    defer { running -= 1 }
    switch await read(from: entries.count, limit: Self.pageSize) {
    case let .success(page):
      let found = await art(for: page, known: art)
      guard isCurrent(load) else {
        return
      }

      let shown = Set(entries.map(\.id))
      show(entries + page.filter { !shown.contains($0.id) }, art: found, full: page.count == Self.pageSize)

    case .failure:
      guard isCurrent(load) else {
        return
      }

      pageFailed = true
      pageRequest = nil
    }
  }

  /// Reads the page asked for while a read ran, if it is still the next
  /// page and no read runs now. A page asked for by a task since cancelled
  /// stays asked for.
  func loadPendingPage() async {
    guard running == 0, !Task.isCancelled, let pending = pendingPage else {
      return
    }

    pendingPage = nil
    guard pending == entries.count else {
      return
    }

    await loadMore()
  }

  /// The entries loaded that come after `page`, the newest ones, or none if
  /// `page` stops short of the first loaded: entries never read may then lie
  /// between them, and the next page, found by its offset, would skip them.
  func entriesFollowing(_ page: [JournalEntry]) -> [JournalEntry] {
    guard let last = page.last, let first = entries.first, !first.precedes(last) else {
      return []
    }

    return entries.filter { $0.precedes(last) }
  }

  /// Reads again the entry of each open detail that `page`, which the reload
  /// numbered `load` read, does not hold, and pops the detail if the journal
  /// no longer holds it. An entry outside the reload's window, such as the
  /// oldest after a draw is saved, is not gone, so its detail stays; only a
  /// store that answers without it pops it. A store that cannot be read pops
  /// nothing, and nor does a reload a newer one overtook.
  func checkDetails(after load: Int, notIn page: [JournalEntry]) async {
    let unseen = JournalRoute.entries(on: path, notIn: Set(page.map(\.id)))
    guard !unseen.isEmpty, case let .success(held) = await store.held(unseen), isCurrent(load) else {
      return
    }

    let kept = Dictionary(uniqueKeysWithValues: keepingSavedNotes(held).map { ($0.id, $0) })
    let gone = Set(unseen).subtracting(kept.keys)
    path = JournalRoute.keeping(path) { !gone.contains($0) }
    // A detail past the window shows its entry as now saved, so a note
    // changed elsewhere, such as from Draw, shows there too, and in its row
    // if one is listed.
    opened.merge(kept.filter { opened[$0.key] != nil }) { _, now in now }
    list(entries.filter { !gone.contains($0.id) }.map { kept[$0.id] ?? $0 })
  }

  /// Starts a read, and returns its number. The store holds every note
  /// saved until now, so this read answers with them, and only this read may
  /// change what is shown: those notes need no more keeping.
  func begin() -> Int {
    latestLoad += 1
    running += 1
    notesSaved = [:]
    return latestLoad
  }

  /// Shows `loaded`, newest first, with the art of their decks. `full` is
  /// whether the last page read was full, so more may remain.
  func show(_ loaded: [JournalEntry], art found: [String: DeckArt], full: Bool) {
    list(keepingSavedNotes(loaded))
    art = found
    hasMore = full
    loadFailure = nil
    pageFailed = false
    clearWriteFailure()
  }

  /// A page of the journal, or why it could not be read.
  func read(from offset: Int, limit: Int) async -> Result<[JournalEntry], JournalError> {
    do {
      return try await .success(store.page(newestFirstFrom: offset, limit: limit))
    } catch {
      return .failure(error)
    }
  }

  /// `known`, with the art of every deck `page` comes from that it lacks,
  /// each looked up once.
  func art(for page: [JournalEntry], known: [String: DeckArt]) async -> [String: DeckArt] {
    var found = known
    for deckID in Set(page.map(\.deckID)).sorted() where found[deckID] == nil {
      found[deckID] = await decks.rowArt(ofDeck: deckID)
    }
    return found
  }
}
