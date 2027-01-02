public import DeckLibrary
public import Observation
import os
public import Settings
public import TarotCore

/// The Reference area's state: the active deck's groups, each group's cards,
/// a card's detail and the way it lies, a search over the deck's cards, the
/// cards last viewed, the previews of the decks the wearer does not own, and
/// the path through them (FR-REF-1 to FR-REF-6, FR-REF-8).
///
/// It reads the deck through ``DeckBrowsing``, which can only read, so
/// browsing never records a reading (FR-REF-7). The path is a plain value
/// the navigation stack binds to (ARCH-11), and every page is pushed through
/// ``open(_:)-(CardGroup)`` or ``open(_:)-(CardPosition)``, so what opening
/// a card does is decided here, in one place (ARCH-12). A search result and
/// a recently viewed card open their card the same way, and every card opened
/// is recorded as viewed there.
///
/// The cards last viewed are kept through a ``ListSettingsStore`` alone, never
/// the journal (FR-REF-7) and never a switch such as reversals (ADR-0003,
/// docs/adr/0022).
@MainActor
@Observable
public final class ReferenceModel {
  // MARK: Lifecycle

  /// A model that browses the active deck of `library` and keeps the cards
  /// last viewed in `recents`. Nothing is read until ``load()``.
  public init(library: any DeckBrowsing, recents: any ListSettingsStore) {
    self.library = library
    self.recentsStore = recents
  }

  // MARK: Public

  /// Where the deck stands. Loading until the first ``load()`` answers.
  public private(set) var status = ReferenceStatus.loading

  /// How many Retries have been asked for. The load task is keyed on it, so
  /// each Retry starts one load (ARCH-8).
  public private(set) var loadAttempt = 0

  /// What the wearer has typed into search (FR-REF-5). The search field binds
  /// to it, and ``results`` follow it as it changes, with nothing to submit.
  public var query = ""

  /// The pages pushed past the list of groups, deepest last. The stack's
  /// binding writes it when the wearer goes back, and a card page that
  /// leaves it, or whose place another card takes, forgets the way it lay,
  /// so every page pushed opens upright (re: #158). Art open at full width
  /// goes with its page.
  public var path: [ReferenceRoute] = [] {
    didSet {
      orientations = orientations.filter { $0.key < path.count && path[$0.key] == $0.value.route }
      if artOpenOn != path.last {
        artOpenOn = nil
      }
    }
  }

  /// Whether the wearer is searching: the query holds more than white space.
  /// While searching, the first page shows ``results`` instead of the groups.
  public var isSearching: Bool {
    query.contains { !$0.isWhitespace }
  }

  /// The cards the query finds, best first (FR-REF-5), each with its group's
  /// name and its thumbnail (NFR-3). Empty for a blank query, and until the
  /// deck is read: searching never reads the deck itself.
  public var results: [ReferenceSearchResult] {
    guard let browsed else {
      return []
    }

    return browsed.search.results(for: query).compactMap(browsed.row(for:)).map { row in
      ReferenceSearchResult(
        position: row.position,
        name: row.name,
        spokenName: row.spokenName,
        groupName: browsed.deck.manifest.groups[row.position.group],
        thumbnailURL: row.thumbnailURL,
        aspectRatio: row.aspectRatio,
      )
    }
  }

  /// The cards last viewed, most recent first, each named as the active deck
  /// names it, with its thumbnail (FR-REF-6, NFR-3). Empty until the deck is
  /// read. The first page lists them above the groups.
  public var recentRows: [ReferenceCardRow] {
    guard let browsed else {
      return []
    }

    return recents.positions.compactMap { browsed.row(for: browsed.deck.card($0)) }
  }

  /// The deck's five groups, in group order, each with the deck's own name
  /// and its count. Empty until the deck is read.
  public var groups: [ReferenceGroup] {
    guard let browsed else {
      return []
    }

    let deck = browsed.deck
    return CardGroup.allCases.map { group in
      ReferenceGroup(group: group, name: deck.manifest.groups[group], count: deck.cards(in: group).count)
    }
  }

  /// Reads the active deck, unless it is already read, and then the previews
  /// of the decks the wearer does not own, each time, since what they own
  /// may have changed (docs/adr/0035).
  public func load() async {
    if status != .ready {
      await loadDeck()
    }
    if status == .ready {
      await loadLockedDecks()
    }
  }

  /// The active deck is another one now, as AppShell reports it: the next
  /// ``load()`` reads it, and a load still running for the old deck changes
  /// nothing. The path stays, because every deck has the same positions, so
  /// an open card becomes the new deck's (FR-DECK-2, docs/adr/0030). The old
  /// deck is dropped at once: the wearer may not own it any more (IAP-8).
  public func activeDeckChanged() {
    latestLoad += 1
    browsed = nil
    status = .loading
    artOpenOn = nil
  }

  /// Asks for the deck to be read again, if it failed: the load task, keyed
  /// on ``loadAttempt``, runs once more.
  public func requestRetry() {
    guard status == .failed else {
      return
    }

    status = .loading
    loadAttempt += 1
  }

  /// Pushes a group's list of cards, with no card in focus yet, so the list
  /// settling on its first card plays no detent. The count of detents runs
  /// on: the list plays one whenever it changes, so it never goes back.
  public func open(_ group: CardGroup) {
    if push(.group(group)) {
      focus.clear()
    }
  }

  /// Pushes a card's detail, upright, and records it as the card viewed
  /// last. Every way of opening a card comes through here: a group's row, a
  /// search result, and a recent card. A tap on the card already on top
  /// changes nothing: not the way it lies, and not the cards viewed.
  public func open(_ position: CardPosition) {
    if push(.card(position)) {
      recents.record(position)
      recentsChanged = true
    }
  }

  /// Which way up the card at `position` lies (FR-REF-4). Every card opens
  /// upright (assumed default on #33), and each page on the path lies its
  /// own way, so flipping one never turns another, even another copy of the
  /// same card that fast taps stacked beneath it (re: #158).
  ///
  /// It answers for the copy nearest the top of the path, the only copy of
  /// a card that can be on screen: the stack never holds a card directly
  /// on top of itself.
  public func orientation(of position: CardPosition) -> Orientation {
    orientation(of: .card(position))
  }

  /// Turns the card at `position` the other way up: the art turns, and the
  /// other meaning comes first. Only its copy nearest the top of the path
  /// turns. A card that is not on the path has no page to turn.
  public func flip(_ position: CardPosition) {
    flip(.card(position))
  }

  /// Writes the cards last viewed to the store, so they are there at the
  /// next launch. The view runs it in a task keyed on ``recents`` (ARCH-8).
  ///
  /// It writes nothing until the stored cards have been read, so a launch
  /// never overwrites them with its own empty list, and nothing until a card
  /// is viewed.
  public func saveRecents() async {
    guard recentsRead, recentsChanged else {
      return
    }

    await recentsStore.set(.recentCards, to: recents.stored)
  }

  /// The deck's name for `group`, or `nil` until the deck is read.
  public func groupName(_ group: CardGroup) -> String? {
    browsed?.deck.manifest.groups[group]
  }

  /// The cards of `group` in the deck's running order, each with its
  /// thumbnail (FR-REF-2, NFR-3). Empty until the deck is read.
  public func rows(in group: CardGroup) -> [ReferenceCardRow] {
    guard let browsed else {
      return []
    }

    return browsed.deck.cards(in: group).compactMap(browsed.row(for:))
  }

  /// The detail of the card at `position`, lying as
  /// ``orientation(of:)`` says, or `nil` until the deck is read.
  public func detail(for position: CardPosition) -> ReferenceCardDetail? {
    guard let browsed else {
      return nil
    }

    return ReferenceCardDetail(
      card: browsed.deck.card(position),
      groupName: browsed.deck.manifest.groups[position.group],
      orientation: orientation(of: position),
      images: browsed.images,
      aspectRatio: browsed.deck.manifest.aspectRatio,
    )
  }

  // MARK: Internal

  /// The cards last viewed. The view keys the task that saves them on it.
  private(set) var recents = RecentCards()

  /// The card in focus in the group's list on screen, and the detents its
  /// moves have played. ``focusedCard`` reads and moves it.
  var focus = CardFocus()

  /// Whether the screen is dimmed in Always On, as the page hears it from
  /// its environment through ``noteAlwaysOn(_:)``. No detent plays while it
  /// is (UX-6). Not observed: it changes what the next move plays, never
  /// what is drawn.
  @ObservationIgnored var isAlwaysOn = false

  /// The card page whose art is open at the full width of the screen, or
  /// `nil` for none (ARCH-11). See ReferenceModel+Art.swift.
  var artOpenOn: ReferenceRoute?

  /// The previews of the decks the wearer does not own, once read. They hold
  /// each deck's preview cards and no other, so nothing here can show more.
  var lockedDecks: [DeckPreview] = []

  /// How many reads of the previews have begun, so an older one can tell it
  /// was overtaken.
  @ObservationIgnored var lockedDeckReads = 0

  /// The library the decks are read from.
  let library: any DeckBrowsing

  /// Which way up the card on the page `route` lies, in its copy nearest the
  /// top of the path; upright if it is not on it.
  func orientation(of route: ReferenceRoute) -> Orientation {
    path.lastIndex(of: route).flatMap { orientations[$0]?.orientation } ?? .upright
  }

  /// Turns the card on the page `route` the other way up, in its copy
  /// nearest the top of the path.
  func flip(_ route: ReferenceRoute) {
    guard let page = path.lastIndex(of: route) else {
      return
    }

    orientations[page] = PageOrientation(route: route, orientation: orientation(of: route).flipped)
  }

  /// Pushes `route`, unless it is already the page on top: a second tap
  /// that lands before the first push shows must not stack the page twice.
  /// Answers whether it pushed.
  @discardableResult
  func push(_ route: ReferenceRoute) -> Bool {
    guard path.last != route else {
      return false
    }

    path.append(route)
    return true
  }

  // MARK: Private

  /// The way one card page lies, with its route, so a page whose card
  /// changed under the same index is never taken for it.
  private struct PageOrientation {
    let route: ReferenceRoute
    let orientation: Orientation
  }

  /// The deck that was read, where its images are, and the search over its
  /// cards, built once with the deck.
  private struct Browsed {
    // MARK: Lifecycle

    init(deck: ResolvedDeck, images: DeckImages) {
      self.deck = deck
      self.images = images
      self.search = CardSearch(deck: deck)
    }

    // MARK: Internal

    let deck: ResolvedDeck
    let images: DeckImages
    let search: CardSearch

    /// `card` as a row shows it: its name beside its thumbnail.
    func row(for card: ResolvedCard) -> ReferenceCardRow? {
      ReferenceCardRow(card: card, images: images, aspectRatio: deck.manifest.aspectRatio)
    }
  }

  private static let logger = Logger(subsystem: "com.creekmasons.ChronoTarot", category: "ReferenceFeature")

  /// Where the cards last viewed are kept between launches.
  private let recentsStore: any ListSettingsStore

  /// The way each card page on the path lies, when it is not upright,
  /// keyed by the page's index on the path.
  private var orientations: [Int: PageOrientation] = [:]

  /// Whether the cards viewed at earlier launches have been read.
  @ObservationIgnored private var recentsRead = false

  /// Whether a card has been viewed since launch.
  @ObservationIgnored private var recentsChanged = false

  /// The deck, once read.
  private var browsed: Browsed?

  /// The number of the last load started, so an older load can tell it was
  /// overtaken.
  @ObservationIgnored private var latestLoad = 0

  /// Reads the active deck. A failure shows as
  /// ``ReferenceStatus/failed``, and a load that tries again after one shows
  /// ``ReferenceStatus/loading`` while it reads, not the old failure.
  ///
  /// A load whose task was cancelled, or that a newer load started after,
  /// changes nothing when it answers, so an older answer never replaces a
  /// newer one.
  ///
  /// The first load also reads the cards viewed at earlier launches, which
  /// follow any viewed since.
  private func loadDeck() async {
    status = .loading
    latestLoad += 1
    let load = latestLoad
    await readRecents()
    let outcome: Result<Browsed, DeckLibraryError>
    do {
      let deck = try await library.activeDeck()
      outcome = try await .success(Browsed(deck: deck, images: library.images(inDeck: deck.manifest.id)))
    } catch {
      outcome = .failure(error)
    }
    guard !Task.isCancelled, load == latestLoad else {
      return
    }

    switch outcome {
    case let .success(read):
      browsed = read
      status = .ready

    case let .failure(error):
      Self.logger.error("Reference could not read the deck: \(String(describing: error), privacy: .public)")
      status = .failed
    }
  }

  /// Reads the cards viewed at earlier launches, once, behind any viewed
  /// since.
  private func readRecents() async {
    guard !recentsRead else {
      return
    }

    let stored = await RecentCards(stored: recentsStore.list(.recentCards))
    recents = recents.merged(over: stored)
    recentsRead = true
  }
}
