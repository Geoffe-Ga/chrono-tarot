public import DeckStore
public import Foundation
import os
public import Settings
public import TarotCore

/// The decks the app has, read once from a ``DeckSource`` and kept
/// (docs/SPEC.md 9.2 and 2.3).
///
/// The composition root builds one and hands it to what needs decks (ARCH-5).
/// The first request reads the source, then decodes, layers and checks every
/// pack off the main actor; every later request is served from memory.
/// Requests that arrive while that first load is running wait for it rather
/// than starting their own, so the source is read once however many callers
/// ask at once. A load that fails is not kept: the next request tries again.
///
/// The load runs inside the first caller's task, and the others wait on
/// continuations the library resumes, so no unstructured task is started
/// (ARCH-8).
///
/// That caller's cancellation is its own. If its task is cancelled and the
/// load fails, the failure may be the cancellation, which a source that
/// honours cancellation reports as an error of its own, so it is not handed
/// to the callers waiting: the first of them takes the load over in its own
/// task, and the rest go on waiting for that. Only the cancelled caller gets
/// the error. A load that succeeds is kept whoever was cancelled.
///
/// Which deck is active is decided here and nowhere else, from what the
/// wearer chose and what they own (docs/adr/0030). Neither is kept: both are
/// asked for each time the answer can matter, so a choice, a purchase or a
/// refund applies from the next request. While what they own is unknown, a
/// request that depends on it throws ``DeckLibraryError/ownershipUnknown(_:)``
/// and the stored choice stays as it is, rather than a deck they paid for
/// reading as locked (docs/adr/0037).
public actor DeckLibrary: DeckBrowsing, DeckChoosing, DeckCrediting, DeckLookup {
  // MARK: Lifecycle

  /// A library over `source`, which keeps the wearer's choice of deck in
  /// `choices` and asks `entitlements` which decks they have bought. Nothing
  /// is read until a deck is asked for.
  public init(source: any DeckSource, choices: any ChoiceSettingsStore, entitlements: any EntitlementProvider) {
    self.source = source
    self.choices = choices
    self.entitlements = entitlements
  }

  // MARK: Public

  /// The deck the app opens on: the first free deck, in the source's order
  /// (IAP-12). It is chosen from the packs' content, not from a constant, so
  /// a new pack needs no code change (docs/SPEC.md 10.1).
  ///
  /// - Throws: ``DeckLibraryError/noFreeDeck`` if no pack is free, or why the
  ///   packs could not be loaded.
  public func defaultDeck() async throws(DeckLibraryError) -> ResolvedDeck {
    try await catalog().defaultEntry().deck
  }

  /// The deck with identifier `id`, such as `waite-smith-1909`.
  ///
  /// - Throws: ``DeckLibraryError/deckNotFound(_:)`` if no pack has it, or
  ///   why the packs could not be loaded.
  public func deck(id: String) async throws(DeckLibraryError) -> ResolvedDeck {
    try await catalog().entry(id: id).deck
  }

  /// The file of a card's image or thumbnail in the deck with identifier `id`.
  ///
  /// The file exists: a pack missing any image is rejected when it loads
  /// (docs/SPEC.md 8.5). Decoding it is the view's work (DATA-3).
  ///
  /// - Throws: ``DeckLibraryError/deckNotOwned(_:)`` if the wearer does not
  ///   own the deck and the card is not one of its preview cards (IAP-8),
  ///   ``DeckLibraryError/deckNotFound(_:)`` if no pack has the deck, or why
  ///   the packs could not be loaded.
  public func imageURL(
    _ image: CardImage,
    at position: CardPosition,
    inDeck id: String,
  ) async throws(DeckLibraryError) -> URL {
    try await images(inDeck: id).requiredURL(image, at: position, inDeck: id)
  }

  /// The deck the app shows and draws from: the one the wearer chose, while
  /// the app has it and they own it, and the default deck otherwise
  /// (FR-DECK-2, IAP-8). This is the one definition of "active", which Draw,
  /// Reference and the intents all read (docs/adr/0021, docs/adr/0030).
  ///
  /// Falling back leaves the wearer's choice stored, so a deck that comes
  /// back, such as one restored after a refund, is active again.
  ///
  /// - Throws: ``DeckLibraryError/noFreeDeck`` if no pack is free, or why the
  ///   packs could not be loaded.
  public func activeDeck() async throws(DeckLibraryError) -> ResolvedDeck {
    let catalog = try await catalog()
    let chosen = await chosenID()
    return try await activeEntry(in: catalog, chosen: chosen, having: bought(in: catalog, deciding: chosen)).deck
  }

  /// The active deck, as ``activeDeck()`` has it, and where its images are,
  /// from one answer about what the wearer owns. Asked for one after the
  /// other, a refund between the two would leave a card of a deck whose art
  /// is refused. The active deck is owned, so every card's image is named.
  ///
  /// - Throws: what ``activeDeck()`` does.
  public func activeDeckWithImages() async throws(DeckLibraryError) -> (deck: ResolvedDeck, images: DeckImages) {
    let catalog = try await catalog()
    let chosen = await chosenID()
    let bought = await bought(in: catalog, deciding: chosen)
    let active = try activeEntry(in: catalog, chosen: chosen, having: bought)
    return try (active.deck, active.images(having: bought))
  }

  public func decks() async throws(DeckLibraryError) -> [CatalogDeck] {
    let catalog = try await catalog()
    let bought = await bought(in: catalog)
    let chosen = await chosenID()
    let active = try activeEntry(in: catalog, chosen: chosen, having: bought).deck.manifest.id
    let decks = try catalog.entries.map { entry throws(DeckLibraryError) in
      try CatalogDeck(
        id: entry.deck.manifest.id,
        name: entry.deck.manifest.name,
        isOwned: entry.isOwned(having: bought),
        isActive: entry.deck.manifest.id == active,
        isChosen: entry.deck.manifest.id == chosen,
      )
    }
    return decks.filter(\.isOwned) + decks.filter { !$0.isOwned }
  }

  public func preview(ofDeck id: String) async throws(DeckLibraryError) -> DeckPreview {
    try await catalog().entry(id: id).preview
  }

  public func lockedDecks() async throws(DeckLibraryError) -> [DeckPreview] {
    let catalog = try await catalog()
    let bought = await bought(in: catalog)
    return try catalog.entries
      .map { entry throws(DeckLibraryError) in try entry.isOwned(having: bought) ? nil : entry.preview }
      .compactMap(\.self)
  }

  public func attributions() async throws(DeckLibraryError) -> [DeckAttribution] {
    try await catalog().entries.map { DeckAttribution($0.deck.manifest) }
  }

  public func choose(deck id: String) async throws(DeckLibraryError) {
    let catalog = try await catalog()
    let entry = try catalog.entry(id: id)
    guard try await entry.isOwned(having: bought(in: catalog, deciding: id)) else {
      throw .deckNotOwned(id)
    }

    await choices.set(.activeDeck, to: id)
  }

  /// Where the images of the deck with identifier `id` are: every card's if
  /// the wearer owns it, and its preview cards' alone if they do not (IAP-8,
  /// docs/adr/0035). What they own is asked for each time, for a deck that is
  /// sold.
  ///
  /// - Throws: ``DeckLibraryError/deckNotFound(_:)`` if no pack has the
  ///   deck, or why the packs could not be loaded.
  public func images(inDeck id: String) async throws(DeckLibraryError) -> DeckImages {
    let catalog = try await catalog()
    return try await catalog.entry(id: id).images(having: bought(in: catalog, deciding: id))
  }

  // MARK: Internal

  /// How many callers are waiting for the load in progress. Tests use it to
  /// make a request while a load is running.
  var waitingCount: Int {
    waiting.count
  }

  // MARK: Private

  private typealias Outcome = Result<DeckCatalog, DeckLibraryError>

  /// What a waiting caller is told when the load it waited for ends.
  private enum Answer {
    /// The load ended with this outcome.
    case finished(Outcome)

    /// The caller running the load was cancelled and the load failed, so
    /// this caller runs it again, in its own task.
    case takeOver
  }

  /// Where the one load stands.
  private enum State {
    /// Nothing is loaded, and no load is running.
    case idle

    /// A load is running.
    case loading

    /// The decks are loaded.
    case loaded(DeckCatalog)
  }

  private static let logger = Logger(subsystem: "com.creekmasons.ChronoTarot", category: "DeckLibrary")

  private let source: any DeckSource

  /// Where the wearer's choice of deck is kept between launches.
  private let choices: any ChoiceSettingsStore

  /// Which decks the wearer has bought.
  private let entitlements: any EntitlementProvider

  private var state = State.idle

  /// The callers waiting for the running load. A caller cancelled while it
  /// waits is still answered with the load's outcome: there is no other error
  /// to give it, and every load ends. Tests bound the wait instead (#228).
  private var waiting: [CheckedContinuation<Answer, Never>] = []

  /// Which decks of `catalog` the wearer has bought, asked for each time.
  private func bought(in catalog: DeckCatalog) async -> DeckOwnership {
    await entitlements.ownedDecks(among: catalog.products)
  }

  /// Which decks of `catalog` the wearer has bought, for a question about the
  /// deck `id` alone. The store is asked only if that deck is sold: a free
  /// one, or one the app does not have, is answered without it (IAP-7), and
  /// asking took most of the time a draw spent choosing its card (NFR-2,
  /// docs/performance.md). Unasked, the answer is ``DeckOwnership/unknown``,
  /// so it can never unlock or lock a deck.
  private func bought(in catalog: DeckCatalog, deciding id: String?) async -> DeckOwnership {
    guard catalog.products.contains(where: { $0.deckID == id }) else {
      return .unknown
    }

    return await bought(in: catalog)
  }

  /// The identifier of the deck the wearer last chose, or `nil` before that.
  private func chosenID() async -> String? {
    await choices.value(of: .activeDeck)
  }

  /// The deck of `catalog` in use by a wearer who chose `chosen` and has
  /// bought `bought`. A choice that cannot be used is logged, never
  /// overwritten.
  private func activeEntry(
    in catalog: DeckCatalog,
    chosen: String?,
    having bought: DeckOwnership,
  ) throws(DeckLibraryError) -> DeckCatalog.Entry {
    let active = try catalog.activeEntry(chosen: chosen, having: bought)
    if let chosen, active.deck.manifest.id != chosen {
      Self.logger.notice("The chosen deck \(chosen, privacy: .public) is not owned or not here; using the free deck")
    }
    return active
  }

  /// The loaded decks: from memory, from the load already running, or from a
  /// new load in this caller's task.
  private func catalog() async throws(DeckLibraryError) -> DeckCatalog {
    switch state {
    case let .loaded(catalog):
      return catalog

    case .loading:
      let answer = await withCheckedContinuation { continuation in
        waiting.append(continuation)
      }
      switch answer {
      case let .finished(outcome):
        return try outcome.get()

      case .takeOver:
        return try await run()
      }

    case .idle:
      state = .loading
      return try await run()
    }
  }

  /// Runs the load in this caller's task, then answers the callers waiting
  /// for it, or, if this caller was cancelled and the load failed, hands the
  /// load to the first of them.
  private func run() async throws(DeckLibraryError) -> DeckCatalog {
    let outcome = await load()
    if case .failure = outcome, Task.isCancelled, !waiting.isEmpty {
      waiting.removeFirst().resume(returning: .takeOver)
      return try outcome.get()
    }
    finish(outcome)
    return try outcome.get()
  }

  /// Keeps a successful load, forgets a failed one, and answers every caller
  /// that waited for it.
  private func finish(_ outcome: Outcome) {
    switch outcome {
    case let .success(catalog):
      state = .loaded(catalog)
      Self.logger.info("Loaded \(catalog.entries.count, privacy: .public) deck packs")

    case let .failure(error):
      state = .idle
      Self.logger.error("Deck packs failed to load: \(String(describing: error), privacy: .public)")
    }
    let answered = waiting
    waiting = []
    for continuation in answered {
      continuation.resume(returning: .finished(outcome))
    }
  }

  private func load() async -> Outcome {
    do {
      return try await .success(DeckCatalog(packs: source.packs()))
    } catch {
      return .failure(error)
    }
  }
}
