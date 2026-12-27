public import Foundation

/// What a tap on the card-of-the-day widget opens in the app (FR-SYS-4,
/// docs/adr/0033): a value here and a URL between the two processes. The
/// widget writes the URL and the app reads it, both through this type.
///
/// The app registers no URL scheme. WidgetKit hands a widget's URL to its own
/// app alone, so no other app or web page can send one.
public enum CardOfTheDayLink: Hashable, Sendable {
  /// Draw, where the wearer can draw today's card or, if it is not known
  /// whether there is one, find out. It draws nothing (FR-DAY-3).
  case draw

  /// The card saved as the journal entry with this id.
  case card(UUID)

  // MARK: Lifecycle

  /// The link `url` holds, or `nil` if it is not exactly one this version
  /// writes.
  public init?(_ url: URL) {
    let written = url.absoluteString
    if written == Self.address {
      self = .draw
      return
    }
    guard let id = UUID(uuidString: url.lastPathComponent), written == Self.address(of: id) else {
      return nil
    }

    self = .card(id)
  }

  // MARK: Public

  /// The link as the URL a widget carries. It is never `nil` for these
  /// addresses; Foundation's initializer is optional, and so is what
  /// `widgetURL(_:)` takes.
  public var url: URL? {
    switch self {
    case .draw: URL(string: Self.address)
    case let .card(id): URL(string: Self.address(of: id))
    }
  }

  // MARK: Private

  private static let address = "chronotarot://card-of-the-day"

  private static func address(of id: UUID) -> String {
    "\(address)/\(id.uuidString)"
  }
}
