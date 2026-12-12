import Foundation
public import TarotCore

/// One of the deck's five groups, as Reference lists it (FR-REF-1): the
/// deck's own name for it and how many cards it holds.
public struct ReferenceGroup: Hashable, Sendable, Identifiable {
  // MARK: Lifecycle

  /// The group `group`, called `name`, holding `count` cards.
  init(group: CardGroup, name: String, count: Int) {
    self.group = group
    self.name = name
    self.count = count
  }

  // MARK: Public

  /// Which group it is.
  public let group: CardGroup

  /// The deck's name for the group, such as "Coupes".
  public let name: String

  /// How many cards the group holds.
  public let count: Int

  public var id: CardGroup {
    group
  }

  // MARK: Internal

  /// How many cards it holds, in words, as the catalog's plural puts it.
  var countLine: String {
    countLine(format: ReferenceCopy.groupCount.string)
  }

  /// The row's identifier for UI tests: `reference.group.<group>`.
  var identifier: String {
    "reference.group.\(group.rawValue)"
  }

  /// The count laid out by `format`, whose one placeholder takes it.
  func countLine(format: String) -> String {
    String.localizedStringWithFormat(format, count)
  }
}
