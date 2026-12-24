import AppIntents
import DeckLibrary
import DeckStore
import Foundation
import Settings
import TarotCore
import Testing
import TestSupport
@testable import AppShell

/// How Siri and Shortcuts find a card (FR-SYS-2): by identifier, by
/// Reference's search, and from the whole deck, as text and nothing else.
struct CardQueryTests {
  // MARK: Internal

  @Test
  func `searching finds the cards Reference's search finds, in its order`() async throws {
    let deck = try await FixtureDeckSource.deck("fixture-deck")
    let query = try Self.query()
    for words in ["la force", "XI", "3", "title", "dawn"] {
      let expected = CardSearch(deck: deck).results(for: words)
      #expect(!expected.isEmpty)
      #expect(try await query.entities(matching: words).map(\.id) == expected.map(\.position.rawValue))
    }
    #expect(try await query.entities(matching: "no such card").isEmpty)
  }

  @Test
  func `identifiers find their cards, in the order asked, named as the deck names them`() async throws {
    let found = try await Self.query().entities(for: ["swords.03", "major.13", "major.08"])
    #expect(found.map(\.id) == ["swords.03", "major.13", "major.08"])
    #expect(found.map(Self.title) == ["Title swords.03", "Title major.13", "La Force"])
  }

  @Test
  func `an identifier that names no card is left out, and the others are still found`() async throws {
    let found = try await Self.query().entities(for: ["major.99", "major.08", "gone"])
    #expect(found.map(\.id) == ["major.08"])
  }

  /// A saved shortcut must reach the intent, which says what is wrong.
  @Test
  func `while the deck cannot be opened, a saved card is still found, unnamed`() async {
    let found = await Self.query(decks: []).entities(for: ["major.08", "gone"])
    #expect(found.map(\.id) == ["major.08"])
    #expect(found.map(Self.title) == ["Card"])
  }

  /// Every card a phrase may name must be suggested, or Siri will not know it.
  @Test
  func `every card is suggested once, in the order Reference lists them`() async throws {
    let deck = try await FixtureDeckSource.deck("fixture-deck")
    let suggested = try await Self.query().suggestedEntities()
    #expect(suggested.map(\.id) == CardGroup.allCases.flatMap(deck.cards(in:)).map(\.position.rawValue))
    #expect(Set(suggested.map(\.id)) == Set(CardPosition.allCases.map(\.rawValue)))
    // The fixture deck runs La Force eleventh, after the card numbered 10.
    #expect(suggested[8].id == "major.11")
    #expect(suggested[11].id == "major.08")
  }

  @Test
  func `with no deck to read, a list or a search says so instead of being empty`() async {
    let query = Self.query(decks: [])
    await #expect(throws: CardQueryError.deckFailed) { try await query.suggestedEntities() }
    await #expect(throws: CardQueryError.deckFailed) { try await query.entities(matching: "la force") }
    #expect(String(localized: CardQueryError.deckFailed.localizedStringResource)
      == "The deck could not be opened. Try again.")
  }

  /// An identifier saved under one deck finds the same card in any other.
  @Test
  func `identifiers are the same in every deck`() async throws {
    let fixture = try await Self.query().suggestedEntities()
    let plain = try await Self.query(decks: [FixtureDeckSource.pack("plain-deck")]).suggestedEntities()
    #expect(Set(fixture.map(\.id)) == Set(plain.map(\.id)))
    #expect(fixture.map(Self.title) != plain.map(Self.title), "the two decks name their cards differently")
  }

  @Test
  func `the value is called a card in Shortcuts`() {
    #expect(CardEntity.typeDisplayRepresentation.name.key == AppShellCopy.cardType.rawValue)
    #expect(String(localized: CardEntity.typeDisplayRepresentation.name) == "Card")
  }

  /// watchOS 27 limits an app's entities to 10 MB in total. A whole deck of
  /// them is held to 8 KB, so nothing larger than a name can be added
  /// unnoticed. Each entity's stored parts must all be strings, which leaves
  /// no place for image data, and what it displays must have no image.
  @Test
  func `a whole deck's entities are text alone, and within 8 KB`() async throws {
    let fixtures = try [FixtureDeckSource.pack("fixture-deck"), FixtureDeckSource.pack("plain-deck")]
    let source = try FixtureDeckSource(packs: fixtures + BundleDeckSource(roots: [Repository.developmentDecks]).packs())
    let names = ["fixture-deck", "plain-deck", "development", "premium-test"]
    let owned = FakeEntitlementProvider(owned: Set(names))
    #expect(source.packs().map(\.directory.lastPathComponent) == names, "every deck in the repository is measured")
    for name in names {
      let choice = InMemorySettingsStore(choices: [.activeDeck: name])
      let library = DeckLibrary(source: source, choices: choice, entitlements: owned)
      #expect(try await library.activeDeck().manifest.id == name)
      let entities = try await IntentLookups(decks: library).allCards()
      #expect(entities.count == 78)
      var bytes = 0
      for entity in entities {
        for part in Mirror(reflecting: entity).children {
          let text = try #require(part.value as? String, "\(part.label ?? "a part") is not text")
          bytes += text.utf8.count
        }
        #expect(entity.displayRepresentation.image == nil)
        #expect(entity.displayRepresentation.subtitle == nil)
        bytes += Self.title(entity).utf8.count
      }
      #expect(bytes > 0)
      #expect(bytes <= 8192, "\(name) takes \(bytes) bytes")
    }
  }

  // MARK: Private

  /// The words Siri and Shortcuts show for `entity`.
  private static func title(_ entity: CardEntity) -> String {
    String(localized: entity.displayRepresentation.title)
  }

  private static func query() throws -> CardQuery {
    try query(decks: [FixtureDeckSource.pack("fixture-deck")])
  }

  /// A query over `decks`, with a dependency manager of its own so tests
  /// running at once never share one.
  private static func query(decks: [DeckPack]) -> CardQuery {
    let query = CardQuery(manager: AppDependencyManager())
    query.lookups = IntentLookups(decks: DeckLibrary(source: FixtureDeckSource(packs: decks)))
    return query
  }
}
