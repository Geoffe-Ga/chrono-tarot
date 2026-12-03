import Testing
@testable import TarotCore

struct StubDeckTests {
  @Test
  func `the stub deck holds the first three major arcana in order`() {
    #expect(Deck.stub.cards.map(\.id.rawValue) == ["major.00", "major.01", "major.02"])
  }

  @Test
  func `each stub card has its title`() {
    #expect(Deck.stub.cards.map(\.title) == ["The Fool", "The Magician", "The High Priestess"])
  }

  @Test
  func `the stub deck has a name`() {
    #expect(Deck.stub.name == "Stub deck")
  }

  @Test
  func `cards with the same position identifier have the same identity`() {
    let fool = CardID("major.00")
    #expect(Deck.stub.cards.first?.id == fool)
    #expect(Deck.stub.cards.last?.id != fool)
  }
}
