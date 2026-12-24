public import AppIntents
import Foundation
import TarotCore

/// A card as Siri and the Shortcuts app know it: its position and its name,
/// and nothing else (docs/SPEC.md 7.6, FR-SYS-2).
///
/// It is text alone, never image data, because watchOS 27 limits an app's
/// entities to 10 MB in total. It does not carry the meaning either: the
/// intent reads that from the active deck as it runs, so a shortcut saved
/// under one deck answers from whichever deck is active later
/// (docs/adr/0031).
public struct CardEntity: AppEntity {
  // MARK: Lifecycle

  /// `card` as the deck it comes from names it to VoiceOver, so a card the
  /// deck prints untitled goes by its position's name (docs/SPEC.md 8.5).
  init(card: ResolvedCard) {
    self.id = card.position.rawValue
    self.name = card.spokenName
  }

  /// The card at `position` while no deck can be opened to name it. It goes
  /// by the name of its kind, "Card".
  init(unnamedAt position: CardPosition) {
    self.id = position.rawValue
    self.name = String(localized: Self.typeDisplayRepresentation.name)
  }

  // MARK: Public

  /// What Shortcuts calls this kind of value.
  public static let typeDisplayRepresentation = TypeDisplayRepresentation(
    name: LocalizedStringResource(
      "intent.card.type",
      defaultValue: "Card",
      bundle: AppShellCopy.bundleDescription,
    ),
  )

  /// How the system finds cards.
  public static let defaultQuery = CardQuery()

  /// The card's position, such as `major.08`. The system may keep it in a
  /// shortcut for good; it names the same card in every deck and never
  /// changes (docs/SPEC.md 8.1).
  public let id: String

  /// The card's name, as Siri and Shortcuts show it, with no image.
  public var displayRepresentation: DisplayRepresentation {
    DisplayRepresentation(title: "\(name)")
  }

  // MARK: Internal

  /// The card's name in the deck that was active when it was found.
  let name: String
}
