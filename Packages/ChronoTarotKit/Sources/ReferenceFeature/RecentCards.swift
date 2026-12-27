import TarotCore

/// The cards last viewed in Reference (FR-REF-6): most recent first, each
/// once, and at most ``limit`` of them.
///
/// It holds positions only, never a name, an orientation, a deck or a
/// journal entry, so the list survives a change of deck and shows in the
/// active deck's names (docs/SPEC.md 8.1).
struct RecentCards: Hashable {
  // MARK: Lifecycle

  /// No card viewed.
  init() {
    self.positions = []
  }

  /// The list read back from `stored`, the form ``stored`` writes. An
  /// identifier that names no position is dropped, a repeat after the first
  /// is dropped, and only the first ``limit`` are kept, so a stored list that
  /// was edited or damaged still reads as a list this type could have made.
  init(stored: [String]) {
    self.init(cleaning: stored.compactMap(CardPosition.init(rawValue:)))
  }

  private init(cleaning positions: [CardPosition]) {
    var seen = Set<CardPosition>()
    self.positions = Array(positions.filter { seen.insert($0).inserted }.prefix(Self.limit))
  }

  // MARK: Internal

  /// How many cards the list holds at most (assumed default on #35, which
  /// the owner may revise): one Crown turn's worth above the groups.
  static let limit = 5

  /// The cards, most recently viewed first.
  private(set) var positions: [CardPosition]

  /// The list as it is stored: each position's identifier, most recent first.
  var stored: [String] {
    positions.map(\.rawValue)
  }

  /// Notes that `position` was just viewed: it moves to the front, and the
  /// oldest falls off once the list is full.
  mutating func record(_ position: CardPosition) {
    self = Self(cleaning: [position] + positions)
  }

  /// This list, viewed this session, ahead of `stored`, the list read back
  /// from an earlier launch: a card in both keeps its place in this one.
  func merged(over stored: Self) -> Self {
    Self(cleaning: positions + stored.positions)
  }
}
