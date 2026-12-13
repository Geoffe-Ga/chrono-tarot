import TarotCore
import Testing
@testable import ReferenceFeature

/// The card a group's list has in focus as the Digital Crown turns it, and
/// when that plays the Crown's detent (UX-4, UX-5): once for each move from
/// one card to another, and never for the list settling on its first card,
/// for the same card again, for focus clearing, or while the screen is
/// dimmed in Always On (UX-6).
struct CardFocusTests {
  // MARK: Internal

  @Test
  func `the first card in focus plays no step`() throws {
    var focus = CardFocus()
    try focus.move(to: Self.position("major.00"), isAlwaysOn: false)
    #expect(try focus.current == (Self.position("major.00")))
    #expect(focus.steps == 0)
  }

  @Test
  func `each move to another card plays one step`() throws {
    var focus = CardFocus()
    for raw in ["major.00", "major.01", "major.02", "major.03"] {
      try focus.move(to: Self.position(raw), isAlwaysOn: false)
    }
    #expect(try focus.current == (Self.position("major.03")))
    #expect(focus.steps == 3)
  }

  @Test
  func `the same card again plays no step`() throws {
    var focus = CardFocus()
    let card = try Self.position("major.00")
    focus.move(to: card, isAlwaysOn: false)
    try focus.move(to: Self.position("major.01"), isAlwaysOn: false)
    try focus.move(to: Self.position("major.01"), isAlwaysOn: false)
    #expect(focus.steps == 1)
  }

  @Test
  func `focus clearing plays no step, nor does the card after it`() throws {
    var focus = CardFocus()
    try focus.move(to: Self.position("major.00"), isAlwaysOn: false)
    focus.move(to: nil, isAlwaysOn: false)
    #expect(focus.current == nil)
    try focus.move(to: Self.position("major.01"), isAlwaysOn: false)
    #expect(focus.steps == 0)
    #expect(try focus.current == (Self.position("major.01")))
  }

  @Test
  func `a move while the screen is dimmed plays no step, but still moves`() throws {
    var focus = CardFocus()
    try focus.move(to: Self.position("major.00"), isAlwaysOn: false)
    try focus.move(to: Self.position("major.01"), isAlwaysOn: true)
    #expect(focus.steps == 0)
    #expect(try focus.current == (Self.position("major.01")))
    try focus.move(to: Self.position("major.02"), isAlwaysOn: false)
    #expect(focus.steps == 1, "the first move after the screen lights plays its step")
  }

  @Test
  func `clearing focus forgets the card but keeps the count, so the next card plays no step`() throws {
    var focus = CardFocus()
    try focus.move(to: Self.position("major.00"), isAlwaysOn: false)
    try focus.move(to: Self.position("major.01"), isAlwaysOn: false)
    focus.clear()
    #expect(focus.current == nil)
    #expect(focus.steps == 1)
    try focus.move(to: Self.position("cups.01"), isAlwaysOn: false)
    #expect(focus.steps == 1)
  }

  // MARK: Private

  private static func position(_ raw: String) throws -> CardPosition {
    try #require(CardPosition(rawValue: raw))
  }
}
