public import AppIntents

/// How Siri and the Shortcuts app find cards: by identifier, by the words the
/// wearer says or types, and as a list to choose from (FR-SYS-2). Every
/// answer comes from the deck that is active when it is asked.
public struct CardQuery: EntityStringQuery {
  // MARK: Lifecycle

  /// A query to ask; the system makes one each time it needs cards.
  public init() {
    self.init(manager: .shared)
  }

  /// A query whose dependencies are kept in `manager`: the shared one in the
  /// app, and one of its own in each test, as for ``DrawCardIntent``.
  init(manager: AppDependencyManager) {
    _lookups = Dependency(manager: manager)
  }

  // MARK: Public

  /// The cards these identifiers name, such as those saved in a shortcut. One
  /// that names no card is left out, as Apple asks of a query.
  public func entities(for identifiers: [String]) async -> [CardEntity] {
    await lookups.cards(withIDs: identifiers)
  }

  /// The cards Reference's search finds for `string`, best first.
  public func entities(matching string: String) async throws -> [CardEntity] {
    try await lookups.cards(matching: string)
  }

  /// All 78 cards, in the order Reference lists them. The system also learns
  /// from them which cards an App Shortcut's phrase can name.
  public func suggestedEntities() async throws -> [CardEntity] {
    try await lookups.allCards()
  }

  // MARK: Internal

  /// The composition root's lookups, which the app registers as it starts.
  @Dependency var lookups: IntentLookups
}
