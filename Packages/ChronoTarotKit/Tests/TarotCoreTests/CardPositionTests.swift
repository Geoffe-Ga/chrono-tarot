import Testing
@testable import TarotCore

struct CardPositionTests {
  // MARK: Internal

  @Test
  func `there are exactly 78 positions, from major 00 to pentacles 14, in tarot order`() {
    #expect(CardPosition.allCases.map(\.rawValue) == Self.expectedIdentifiers)
    #expect(CardPosition.allCases.count == 78)
  }

  @Test(arguments: expectedIdentifiers)
  func `every identifier round-trips through its position`(identifier: String) throws {
    let position = try #require(CardPosition(rawValue: identifier))
    #expect(position.rawValue == identifier)
  }

  @Test(arguments: [
    "major.22",
    "wands.00",
    "wands.15",
    "coins.01",
    "major.8",
    "major.008",
    "major",
    "",
    "major.0a",
    ".01",
    // Swift reads "+1" as the integer 1, and splitting can drop empty parts.
    "major.+1",
    "major..01",
    ".major.01",
    "major.01.",
  ])
  func `a malformed or out-of-range identifier names no position`(identifier: String) {
    #expect(CardPosition(rawValue: identifier) == nil)
  }

  @Test(arguments: zip(
    1 ... 14,
    [Rank.ace, .two, .three, .four, .five, .six, .seven, .eight, .nine, .ten, .page, .knight, .queen, .king],
  ))
  func `a minor position's number is its rank`(number: Int, rank: Rank) throws {
    for suit in ["wands", "cups", "swords", "pentacles"] {
      let position = try #require(CardPosition(rawValue: "\(suit).\(Self.twoDigits(number))"))
      #expect(position.rank == rank)
      #expect(position.number == number)
    }
  }

  @Test
  func `wands 11 is the page of wands`() throws {
    let position = try #require(CardPosition(rawValue: "wands.11"))
    #expect(position.group == .wands)
    #expect(position.rank == .page)
  }

  @Test
  func `major arcana have no rank`() {
    let majors = CardPosition.allCases.filter { $0.group == .major }
    #expect(majors.count == 22)
    #expect(majors.allSatisfy { $0.rank == nil })
  }

  @Test
  func `every position belongs to the group its identifier names`() {
    for position in CardPosition.allCases {
      #expect(position.rawValue.hasPrefix("\(position.group.rawValue)."))
    }
    #expect(CardGroup.allCases.map(\.rawValue) == ["major", "wands", "cups", "swords", "pentacles"])
  }

  @Test
  func `major 08 is one fixed position, Strength's slot`() throws {
    let strength = try #require(CardPosition(rawValue: "major.08"))
    #expect(strength.group == .major)
    #expect(strength.number == 8)
    #expect(CardPosition.allCases.count(where: { $0 == strength }) == 1)
  }

  @Test
  func `a position's index is its place in the 78`() {
    #expect(CardPosition.allCases.map(\.index) == Array(0 ..< 78))
  }

  // MARK: Private

  /// The 78 identifiers of docs/SPEC.md 8.1, written out independently of
  /// `CardPosition`, so a mistake in its generator cannot hide here.
  private static let expectedIdentifiers: [String] = (0 ... 21).map { "major.\(twoDigits($0))" }
    + ["wands", "cups", "swords", "pentacles"].flatMap { suit in
      (1 ... 14).map { "\(suit).\(twoDigits($0))" }
    }

  private static func twoDigits(_ number: Int) -> String {
    number < 10 ? "0\(number)" : "\(number)"
  }
}
