public import DeckLibrary
public import Foundation
public import Journal
public import Observation

/// The Journal area's state: the saved draws loaded so far, newest first and
/// grouped by day, and the thumbnails their rows show (FR-JRN-1).
///
/// The journal loads in pages (FR-JRN-2). The first load reads one page; the
/// view reports each row that appears, and when one of the last loaded rows
/// does, the model asks for the next page, which the view's page task then
/// loads (ARCH-12). A reload reads as many entries as are already loaded, so
/// a draw saved since shows at the top and the wearer keeps their place.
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
  /// thumbnails in `decks`, and dates them through `calendar`.
  public init(store: any JournalStore, decks: any DeckLookup, calendar: Calendar) {
    self.store = store
    self.decks = decks
    self.calendar = calendar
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

  /// Whether the last reload failed, so the view can say so (ARCH-9). The
  /// entries already loaded stay shown.
  public private(set) var loadFailed = false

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

  /// The pages pushed past the list, which the view's stack is bound to
  /// (ARCH-11). Art found for a detail no longer on it is forgotten.
  public var path: [JournalRoute] = [] {
    didSet {
      detailArt = detailArt.filter { path.contains(.entry($0.key)) }
      opened = opened.filter { path.contains(.entry($0.key)) }
    }
  }

  /// Opens `entry`'s detail, unless it is already the page on top.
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
  /// area may have become stale, such as when the wearer navigates or a draw
  /// is saved, so a draw saved since the last load shows up (docs/SPEC.md
  /// 6.1).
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
    await reload(findingArt: findingArt)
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

  /// The thumbnail of `entry`'s card in its deck (NFR-3), or `nil` if the
  /// deck could not be found or the entry is not loaded.
  public func thumbnail(for entry: JournalEntry) -> JournalThumbnail? {
    guard case let .found(images, aspectRatio) = art[entry.deckID] else {
      return nil
    }

    return JournalThumbnail(url: images.url(.thumbnail, at: entry.position), aspectRatio: aspectRatio)
  }

  // MARK: Internal

  /// The art a deck's rows show: its images and its aspect ratio, or
  /// nothing, when the deck cannot be found.
  enum DeckArt: Equatable {
    /// The deck was found.
    case found(DeckImages, aspectRatio: Double)

    /// The deck could not be found, so its rows show a placeholder.
    case missing
  }

  /// The time `entry` was drawn, in the zone it was drawn in, in the
  /// locale's short style (NFR-7).
  func time(of entry: JournalEntry, locale: Locale) -> String {
    entry.drawnAt.formatted(Date.FormatStyle(
      date: .omitted,
      time: .shortened,
      locale: locale,
      calendar: calendar,
      timeZone: JournalDay.zone(of: entry, calendar: calendar),
    ))
  }

  /// The detail of the loaded entry with `id`, its date formatted for
  /// `locale`, or `nil` if no loaded entry has it.
  func detail(for id: UUID, locale: Locale) -> JournalEntryDetail? {
    guard let entry = entry(id) else {
      return nil
    }

    return JournalEntryDetail(entry: entry, date: date(of: entry, locale: locale), art: detailArt[id] ?? .finding)
  }

  /// The date and time `entry` was drawn, in the zone it was drawn in, in
  /// the locale's abbreviated date and short time (NFR-7).
  func date(of entry: JournalEntry, locale: Locale) -> String {
    entry.drawnAt.formatted(Date.FormatStyle(
      date: .abbreviated,
      time: .shortened,
      locale: locale,
      calendar: calendar,
      timeZone: JournalDay.zone(of: entry, calendar: calendar),
    ))
  }

  /// `day`'s header in `locale`.
  func title(of day: JournalDay, locale: Locale) -> String {
    day.title(locale: locale, calendar: calendar)
  }

  // MARK: Private

  private let store: any JournalStore
  private let decks: any DeckLookup

  /// The art of each deck the loaded entries come from, by deck id.
  private var art: [String: DeckArt] = [:]

  /// The art found for each detail on the path, by entry id.
  private var detailArt: [UUID: JournalEntryArt] = [:]

  /// Each entry whose detail is on the path, as it was opened, so a detail
  /// stays readable when a reload's window no longer reaches its entry.
  private var opened: [UUID: JournalEntry] = [:]

  /// The number of the last read started, so an older read can tell it was
  /// overtaken.
  @ObservationIgnored private var latestLoad = 0

  /// How many reads are running.
  @ObservationIgnored private var running = 0

  /// The offset of a page asked for while a read was running, to be read
  /// once no read runs.
  @ObservationIgnored private var pendingPage: Int?

  /// Reads the journal again from the newest entry (``load(findingArt:)``).
  private func reload(findingArt: Bool) async {
    let load = begin()
    defer { running -= 1 }
    let count = max(entries.count, Self.pageSize)
    switch await read(from: 0, limit: count) {
    case let .success(page):
      let found = findingArt ? await art(for: page, known: [:]) : art
      guard isCurrent(load) else {
        return
      }

      show(page, art: found, full: page.count == count)
      await popDeletedDetails(after: load)

    case .failure:
      guard isCurrent(load) else {
        return
      }

      loadFailed = true
    }
    pageRequest = nil
  }

  /// Reads the page after the entries loaded (``loadMore()``).
  private func readNextPage() async {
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
  private func loadPendingPage() async {
    guard running == 0, !Task.isCancelled, let pending = pendingPage else {
      return
    }

    pendingPage = nil
    guard pending == entries.count else {
      return
    }

    await loadMore()
  }

  /// The loaded entry with `id`, or the one whose detail was opened with
  /// it, or `nil`.
  private func entry(_ id: UUID) -> JournalEntry? {
    entries.first { $0.id == id } ?? opened[id]
  }

  /// Pops each detail whose entry the journal no longer holds, after the
  /// reload numbered `load`. An entry outside the reload's window, such as
  /// the oldest after a draw is saved, is not gone, so its detail stays; only
  /// a store that answers without it pops it. A store that cannot be read
  /// pops nothing, and nor does a reload a newer one overtook.
  private func popDeletedDetails(after load: Int) async {
    let shown = Set(entries.map(\.id))
    let unseen = JournalRoute.entries(on: path, notIn: shown)
    guard !unseen.isEmpty, case let .success(held) = await store.holding(unseen), isCurrent(load) else {
      return
    }

    path = JournalRoute.keeping(path) { shown.contains($0) || held.contains($0) }
  }

  /// Starts a read, and returns its number.
  private func begin() -> Int {
    latestLoad += 1
    running += 1
    return latestLoad
  }

  /// Whether the read numbered `load` may change what is shown: its task
  /// was not cancelled, and no newer read has started.
  private func isCurrent(_ load: Int) -> Bool {
    !Task.isCancelled && load == latestLoad
  }

  /// Shows `loaded`, newest first, with the art of their decks. `full` is
  /// whether the last page read was full, so more may remain.
  private func show(_ loaded: [JournalEntry], art found: [String: DeckArt], full: Bool) {
    entries = loaded
    days = JournalDay.group(loaded, calendar: calendar)
    art = found
    hasMore = full
    loadFailed = false
    pageFailed = false
  }

  /// A page of the journal, or why it could not be read.
  private func read(from offset: Int, limit: Int) async -> Result<[JournalEntry], JournalError> {
    do {
      return try await .success(store.page(newestFirstFrom: offset, limit: limit))
    } catch {
      return .failure(error)
    }
  }

  /// `known`, with the art of every deck `page` comes from that it lacks,
  /// each looked up once.
  private func art(for page: [JournalEntry], known: [String: DeckArt]) async -> [String: DeckArt] {
    var found = known
    for deckID in Set(page.map(\.deckID)).sorted() where found[deckID] == nil {
      found[deckID] = await decks.rowArt(ofDeck: deckID)
    }
    return found
  }
}
