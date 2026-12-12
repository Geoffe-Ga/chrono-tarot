public import DeckLibrary
public import Observation
import os
public import TarotCore

/// The Reference area's state: the active deck's groups, each group's cards,
/// a card's detail and the way it lies, a search over the deck's cards, and
/// the path through them (FR-REF-1 to FR-REF-5).
///
/// It reads the deck through ``DeckBrowsing``, which can only read, so
/// browsing never records a reading (FR-REF-7). The path is a plain value
/// the navigation stack binds to (ARCH-11), and every page is pushed through
/// ``open(_:)-(CardGroup)`` or ``open(_:)-(CardPosition)``, so what opening
/// a card does is decided here, in one place (ARCH-12). A search result opens
/// its card the same way.
@MainActor
@Observable
public final class ReferenceModel {
  // MARK: Lifecycle

  /// A model that browses the active deck of `library`. Nothing is read
  /// until ``load()``.
  public init(library: any DeckBrowsing) {
    self.library = library
  }

  // MARK: Public

  /// Where the deck stands. Loading until the first ``load()`` answers.
  public private(set) var status = ReferenceStatus.loading

  /// The pages pushed past the list of groups, deepest last. The stack's
  /// binding writes it when the wearer goes back.
  public var path: [ReferenceRoute] = []

  /// How many Retries have been asked for. The load task is keyed on it, so
  /// each Retry starts one load (ARCH-8).
  public private(set) var loadAttempt = 0

  /// Which way up the open card lies (FR-REF-4). Every card opens upright,
  /// and opening another card sets it upright again (assumed default on #33).
  public private(set) var orientation = Orientation.upright

  /// What the wearer has typed into search (FR-REF-5). The search field binds
  /// to it, and ``results`` follow it as it changes, with nothing to submit.
  public var query = ""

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

    return browsed.search.results(for: query).map { card in
      ReferenceSearchResult(
        position: card.position,
        name: card.name,
        groupName: browsed.deck.manifest.groups[card.position.group],
        thumbnailURL: browsed.images.url(.thumbnail, at: card.position),
        aspectRatio: browsed.aspectRatio,
      )
    }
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

  /// Reads the active deck, unless it is already read. A failure shows as
  /// ``ReferenceStatus/failed``, and a load that tries again after one shows
  /// ``ReferenceStatus/loading`` while it reads, not the old failure.
  ///
  /// A load whose task was cancelled, or that a newer load started after,
  /// changes nothing when it answers, so an older answer never replaces a
  /// newer one.
  public func load() async {
    guard status != .ready else {
      return
    }

    status = .loading
    latestLoad += 1
    let load = latestLoad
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

  /// Asks for the deck to be read again, if it failed: the load task, keyed
  /// on ``loadAttempt``, runs once more.
  public func requestRetry() {
    guard status == .failed else {
      return
    }

    status = .loading
    loadAttempt += 1
  }

  /// Pushes a group's list of cards.
  public func open(_ group: CardGroup) {
    push(.group(group))
  }

  /// Pushes a card's detail, upright. Every way of opening a card comes
  /// through here. A tap on the card already on top changes nothing, not
  /// even the way it lies.
  public func open(_ position: CardPosition) {
    if push(.card(position)) {
      orientation = .upright
    }
  }

  /// Turns the open card the other way up: the art turns, and the other
  /// meaning comes first.
  public func flip() {
    orientation = orientation.flipped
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

    return browsed.deck.cards(in: group).map { card in
      ReferenceCardRow(
        position: card.position,
        name: card.name,
        thumbnailURL: browsed.images.url(.thumbnail, at: card.position),
        aspectRatio: browsed.aspectRatio,
      )
    }
  }

  /// The detail of the card at `position`, lying as ``orientation`` says,
  /// or `nil` until the deck is read.
  public func detail(for position: CardPosition) -> ReferenceCardDetail? {
    guard let browsed else {
      return nil
    }

    let card = browsed.deck.card(position)
    return ReferenceCardDetail(
      position: position,
      name: card.name,
      numeral: card.numeral,
      groupName: browsed.deck.manifest.groups[position.group],
      orientation: orientation,
      meanings: ReferenceMeaning.both(of: card, leading: orientation),
      imageURL: browsed.images.url(.card, at: position),
      aspectRatio: browsed.aspectRatio,
    )
  }

  // MARK: Private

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

    /// The art's width over its height.
    var aspectRatio: Double {
      Double(deck.manifest.aspectRatio.width) / Double(deck.manifest.aspectRatio.height)
    }
  }

  private static let logger = Logger(subsystem: "com.creekmasons.ChronoTarot", category: "ReferenceFeature")

  private let library: any DeckBrowsing

  /// The deck, once read.
  private var browsed: Browsed?

  /// The number of the last load started, so an older load can tell it was
  /// overtaken.
  @ObservationIgnored private var latestLoad = 0

  /// Pushes `route`, unless it is already the page on top: a second tap
  /// that lands before the first push shows must not stack the page twice.
  /// Answers whether it pushed.
  @discardableResult
  private func push(_ route: ReferenceRoute) -> Bool {
    guard path.last != route else {
      return false
    }

    path.append(route)
    return true
  }
}
