public import Foundation
import os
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
public actor DeckLibrary {
  // MARK: Lifecycle

  /// A library over `source`. Nothing is read until a deck is asked for.
  public init(source: any DeckSource) {
    self.source = source
  }

  // MARK: Public

  /// The deck the app opens on: the first free deck, in the source's order
  /// (IAP-12). It is chosen from the packs' content, not from a constant, so
  /// a new pack needs no code change (docs/SPEC.md 10.1).
  ///
  /// - Throws: ``DeckLibraryError/noFreeDeck`` if no pack is free, or why the
  ///   packs could not be loaded.
  public func defaultDeck() async throws(DeckLibraryError) -> ResolvedDeck {
    let catalog = try await catalog()
    guard let entry = catalog.entries.first(where: { $0.deck.manifest.access == .free }) else {
      throw .noFreeDeck
    }

    return entry.deck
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
  /// - Throws: ``DeckLibraryError/deckNotFound(_:)`` if no pack has the
  ///   deck, or why the packs could not be loaded.
  public func imageURL(
    _ image: CardImage,
    at position: CardPosition,
    inDeck id: String,
  ) async throws(DeckLibraryError) -> URL {
    try await catalog()
      .entry(id: id)
      .directory
      .appending(path: image.directory)
      .appending(path: "\(position.rawValue).heic")
  }

  // MARK: Internal

  /// How many callers are waiting for the load in progress. Tests use it to
  /// make a request while a load is running.
  var waitingCount: Int {
    waiting.count
  }

  // MARK: Private

  private typealias Outcome = Result<DeckCatalog, DeckLibraryError>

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
  private var state = State.idle

  /// The callers waiting for the running load.
  private var waiting: [CheckedContinuation<Outcome, Never>] = []

  /// The loaded decks: from memory, from the load already running, or from a
  /// new load in this caller's task.
  private func catalog() async throws(DeckLibraryError) -> DeckCatalog {
    switch state {
    case let .loaded(catalog):
      return catalog

    case .loading:
      return try await withCheckedContinuation { continuation in
        waiting.append(continuation)
      }.get()

    case .idle:
      state = .loading
      let outcome = await load()
      finish(outcome)
      return try outcome.get()
    }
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
      continuation.resume(returning: outcome)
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
