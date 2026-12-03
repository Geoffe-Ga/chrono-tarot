/// A deck pack that passed every rule of docs/SPEC.md 8.5, with each card's
/// base text layered under the deck's overrides (docs/SPEC.md 8.2).
///
/// The only way to make one is to validate a pack, so a `ResolvedDeck` always
/// has 78 cards with non-empty text and the files to show them.
public struct ResolvedDeck: Hashable, Sendable {
  // MARK: Lifecycle

  /// Layers `base` under `manifest`'s overrides and checks every rule.
  ///
  /// - Parameters:
  ///   - manifest: the pack's decoded `deck.json`.
  ///   - base: the base text the deck inherits.
  ///   - files: the pack's regular files, as paths relative to its directory,
  ///     such as `deck.json` and `cards/major.00.heic`.
  /// - Throws: ``DeckValidationError`` listing every rule the pack breaks.
  public init(manifest: DeckManifest, base: BaseText, files: Set<String>) throws(DeckValidationError) {
    let resolved = CardPosition.allCases.compactMap { position in
      base.entry(for: position).map { ResolvedCard(position: position, base: $0, override: manifest.cards[position]) }
    }
    let violations = CardPosition.allCases.filter { base.entry(for: $0) == nil }.map(DeckViolation.missingBaseText)
      + PackFileRules.violations(of: files)
      + resolved.flatMap(CardTextRules.violations)
      + ManifestRules.violations(of: manifest)
    guard violations.isEmpty else {
      throw DeckValidationError(violations: violations)
    }

    self.manifest = manifest
    self.cards = resolved
  }

  // MARK: Public

  /// The pack's manifest: its name, access, theme, group names and provenance.
  public let manifest: DeckManifest

  /// All 78 cards, in position order (``CardPosition/allCases``).
  public let cards: [ResolvedCard]

  /// The card at a position.
  public func card(_ position: CardPosition) -> ResolvedCard {
    cards[position.index]
  }

  /// A group's cards in the deck's running order. Cards with the same order
  /// keep position order.
  public func cards(in group: CardGroup) -> [ResolvedCard] {
    cards
      .filter { $0.position.group == group }
      .sorted { ($0.order, $0.position.index) < ($1.order, $1.position.index) }
  }
}
