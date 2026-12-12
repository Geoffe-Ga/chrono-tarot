import TarotCore
import Testing
@testable import ReferenceFeature

/// The rule for the cards Reference shows as recently viewed (FR-REF-6): most
/// recent first, never twice, at most five (assumed default on #35, which the
/// owner may revise), and stored as position identifiers alone.
struct RecentCardsTests {
  // MARK: Internal

  @Test
  func `viewing Death, then The Star, then Death again shows Death, The Star`() throws {
    var recents = RecentCards()
    try recents.record(Self.position("major.13"))
    try recents.record(Self.position("major.17"))
    try recents.record(Self.position("major.13"))
    #expect(try recents.positions == Self.positions("major.13", "major.17"))
  }

  @Test
  func `the most recent view comes first`() throws {
    var recents = RecentCards()
    for raw in ["cups.01", "cups.02", "cups.03"] {
      try recents.record(Self.position(raw))
    }
    #expect(try recents.positions == Self.positions("cups.03", "cups.02", "cups.01"))
  }

  @Test
  func `viewing the card already first changes nothing`() throws {
    var recents = RecentCards()
    try recents.record(Self.position("major.13"))
    let before = recents
    try recents.record(Self.position("major.13"))
    #expect(recents == before)
  }

  @Test
  func `viewing more than five cards keeps the five most recent`() throws {
    #expect(RecentCards.limit == 5)
    var recents = RecentCards()
    let viewed = ["cups.01", "cups.02", "cups.03", "cups.04", "cups.05", "cups.06"]
    for raw in viewed {
      try recents.record(Self.position(raw))
    }
    #expect(try recents.positions == Self.positions("cups.06", "cups.05", "cups.04", "cups.03", "cups.02"))
  }

  @Test
  func `the stored form is the position identifiers, most recent first`() throws {
    var recents = RecentCards()
    try recents.record(Self.position("major.17"))
    try recents.record(Self.position("wands.14"))
    #expect(recents.stored == ["wands.14", "major.17"])
  }

  @Test
  func `stored identifiers that name no card are dropped`() throws {
    let recents = RecentCards(stored: ["major.22", "major.13", "wands.15", "", "tarot.01", "cups.00", "major.17"])
    #expect(try recents.positions == Self.positions("major.13", "major.17"))
  }

  @Test
  func `a stored list is cleaned of duplicates, keeping the first, and of all past five`() throws {
    let recents = RecentCards(
      stored: ["cups.01", "cups.02", "cups.01", "cups.03", "cups.04", "cups.05", "cups.06", "cups.07"],
    )
    #expect(try recents.positions == Self.positions("cups.01", "cups.02", "cups.03", "cups.04", "cups.05"))
  }

  @Test
  func `nothing stored reads as no recent cards`() {
    #expect(RecentCards(stored: []).positions.isEmpty)
    #expect(RecentCards().positions.isEmpty)
  }

  @Test
  func `cards viewed before the stored list was read come first, then the stored, once each, at most five`() throws {
    var session = RecentCards()
    try session.record(Self.position("major.13"))
    try session.record(Self.position("cups.02"))
    let stored = RecentCards(stored: ["major.13", "wands.01", "wands.02", "wands.03", "wands.04"])
    let merged = session.merged(over: stored)
    #expect(try merged.positions == Self.positions("cups.02", "major.13", "wands.01", "wands.02", "wands.03"))
  }

  // MARK: Private

  private static func position(_ raw: String) throws -> CardPosition {
    try #require(CardPosition(rawValue: raw))
  }

  private static func positions(_ raws: String...) throws -> [CardPosition] {
    try raws.map(position)
  }
}
