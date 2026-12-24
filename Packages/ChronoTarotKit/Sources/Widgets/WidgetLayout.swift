import WidgetKit

/// The accessory families the widget shows in, and what each says of an
/// entry (FR-SYS-4). WidgetKit's own cases exist on watchOS alone, and the
/// package is also built and tested on the Mac (docs/adr/0028).
enum WidgetLayout: CaseIterable {
  /// A round complication: the card's name, or a symbol and one word.
  case circular

  /// A complication in a corner of the face: a symbol, with the words curved
  /// beside it.
  case corner

  /// One line of text on the face.
  case inline

  /// The widest complication, and the Smart Stack: a heading, then the card
  /// and its moon phase.
  case rectangular

  // MARK: Lifecycle

  #if os(watchOS)
  /// The layout for `family`; one this version does not know gets the
  /// rectangular one, which says the most.
  init(_ family: WidgetFamily) {
    switch family {
    case .accessoryCircular: self = .circular
    case .accessoryCorner: self = .corner
    case .accessoryInline: self = .inline
    default: self = .rectangular
    }
  }
  #endif

  // MARK: Internal

  /// The symbol where a layout has one and there is no card to show, or
  /// where the card's phase does not belong: Draw's own, which names no phase.
  static let symbolName = "moon.stars"

  /// What VoiceOver reads for `content`, whatever the layout has room to
  /// show. While the card is hidden for privacy it reads the heading alone,
  /// and while it is not known whether there is one, what to do about it.
  static func spoken(_ content: CardOfTheDayEntry.Content, isHidden: Bool) -> WidgetLine {
    switch content {
    case .invitation: .copy(.invitation)
    case .unknown: .headed(.unknown)
    case .card where isHidden: .copy(.title)
    case let .card(card): .label(card)
    }
  }

  /// The words this layout shows for `content`, or `nil` for its symbol
  /// alone. Before the card is drawn every layout invites; when that is not
  /// known, none does.
  func line(for content: CardOfTheDayEntry.Content) -> WidgetLine? {
    switch (content, self) {
    case (.invitation, .circular): .copy(.draw)
    case (.invitation, _): .copy(.invitation)
    case (.unknown, .circular): nil
    case (.unknown, .rectangular): .copy(.unknown)
    case (.unknown, _): .copy(.title)
    case let (.card(card), .rectangular): .stamped(card)
    case let (.card(card), _): .name(card)
    }
  }
}
