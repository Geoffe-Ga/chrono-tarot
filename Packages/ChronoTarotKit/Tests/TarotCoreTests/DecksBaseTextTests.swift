import Foundation
import Testing
@testable import TarotCore

/// The project's own card text, `Decks/base-text.json`, checked against
/// docs/SPEC.md 6.6, 8.2 and 8.5 and the measurable rules of
/// docs/content-style-guide.md.
///
/// The file holds an entry for all 78 positions (docs/SPEC.md 8.5). No pack is
/// layered on it yet, so this suite is what checks it, running the same
/// ``CardTextRules`` a pack's cards meet.
struct DecksBaseTextTests {
  // MARK: Internal

  @Test
  func `the base text holds exactly the 78 positions`() throws {
    let base = try Self.baseText()
    #expect(Self.positions.count == 78)
    #expect(Set(base.entries.keys) == Set(Self.positions))
  }

  @Test
  func `each Major Arcana title is the traditional English name in Waite–Smith order`() throws {
    let base = try Self.baseText()
    let titles = CardPosition.allCases.filter { $0.group == .major }.map { base.entry(for: $0)?.title }
    #expect(titles == Self.majorTitles)
  }

  @Test
  func `each Minor Arcana title is its rank and suit, in standard order`() throws {
    let base = try Self.baseText()
    let titles = CardPosition.allCases.filter { $0.group != .major }.map { base.entry(for: $0)?.title }
    #expect(titles == Self.minorTitles)
  }

  @Test(arguments: positions)
  func `each card meets the text rules of docs/SPEC.md 8.5`(position: CardPosition) throws {
    let card = try ResolvedCard(position: position, base: Self.entry(position), override: nil)
    let violations = CardTextRules.violations(of: card)
    #expect(violations.isEmpty, "\(violations)")
    #expect(card.numeral == StandardOrder.numeral(of: position))
  }

  @Test(arguments: positions)
  func `each card keeps the style guide's length limits`(position: CardPosition) throws {
    let entry = try Self.entry(position)
    #expect(entry.title.count <= Limit.title)
    #expect(entry.summary.count <= Limit.summary)
    for meaning in [entry.upright, entry.reversed] {
      #expect(Limit.meaning.contains(meaning.count), "\(meaning.count) characters: \(meaning)")
      #expect(Limit.sentences.contains(sentences(in: meaning)), "\(meaning)")
    }
    for keyword in entry.uprightKeywords + entry.reversedKeywords {
      #expect(keyword.count <= Limit.keyword, "\(keyword)")
    }
  }

  @Test(arguments: positions)
  func `each card is punctuated as the style guide says`(position: CardPosition) throws {
    let entry = try Self.entry(position)
    #expect(!entry.summary.hasSuffix("."), "a summary is a phrase, not a sentence")
    #expect(entry.summary.first?.isUppercase == true)
    for meaning in [entry.upright, entry.reversed] {
      #expect(meaning.hasSuffix("."))
      #expect(!meaning.contains { $0 == "!" || $0 == "?" }, "every sentence ends with a full stop: \(meaning)")
    }
    #expect(entry.upright != entry.reversed)
    for keyword in entry.uprightKeywords + entry.reversedKeywords {
      #expect(keyword == keyword.lowercased(), "keywords are lower case: \(keyword)")
      #expect(keyword.unicodeScalars.allSatisfy(Self.keywordScalars.contains), "\(keyword)")
    }
    for text in prose(of: entry) {
      #expect(text == text.trimmingCharacters(in: .whitespacesAndNewlines))
      #expect(!text.contains("  "), "one space between words: \(text)")
      #expect(!text.contains { Self.forbiddenMarks.contains($0) }, "no quotation marks: \(text)")
    }
  }

  @Test(arguments: positions)
  func `each reversed meaning starts by marking the orientation`(position: CardPosition) throws {
    let reversed = try Self.entry(position).reversed
    #expect(Self.reversedOpenings.contains { reversed.hasPrefix($0) }, "\(reversed)")
  }

  @Test(arguments: positions)
  func `each card describes and never predicts, per docs/SPEC.md 6.6`(position: CardPosition) throws {
    let entry = try Self.entry(position)
    for text in prose(of: entry) + entry.uprightKeywords + entry.reversedKeywords {
      let words = Set(words(in: text))
      #expect(words.isDisjoint(with: Self.forbiddenWords), "\(text)")
      for phrase in Self.forbiddenPhrases {
        #expect(!text.lowercased().contains(phrase), "\(phrase): \(text)")
      }
    }
  }

  // MARK: Private

  /// The limits docs/content-style-guide.md sets, in characters (grapheme
  /// clusters). The owner approved them with the guide on 2026-12-27.
  private enum Limit {
    static let title = 20
    static let summary = 40
    static let meaning = 140 ... 280
    static let sentences = 1 ... 3
    static let keyword = 20
  }

  private static let positions = CardPosition.allCases

  private static let majorTitles: [String?] = [
    "The Fool", "The Magician", "The High Priestess", "The Empress", "The Emperor",
    "The Hierophant", "The Lovers", "The Chariot", "Strength", "The Hermit",
    "Wheel of Fortune", "Justice", "The Hanged Man", "Death", "Temperance",
    "The Devil", "The Tower", "The Star", "The Moon", "The Sun",
    "Judgement", "The World",
  ]

  /// Spelt out rather than built from `Rank` and `CardGroup`, so a mistake
  /// there cannot hide itself.
  private static let minorTitles: [String?] = ["Wands", "Cups", "Swords", "Pentacles"].flatMap { suit in
    [
      "Ace", "Two", "Three", "Four", "Five", "Six", "Seven",
      "Eight", "Nine", "Ten", "Page", "Knight", "Queen", "King",
    ].map { rank in "\(rank) of \(suit)" }
  }

  /// The openings docs/content-style-guide.md gives for a reversed meaning.
  private static let reversedOpenings = ["Reversed, ", "When reversed, ", "Upside down, "]

  /// Letters, the space, the hyphen and the typographic apostrophe.
  private static let keywordScalars = CharacterSet.lowercaseLetters.union(CharacterSet(charactersIn: " -’"))

  /// Quotation marks of any kind, and the straight apostrophe, which the
  /// guide replaces with ’. Card text never quotes a source.
  private static let forbiddenMarks: Set<Character> = ["\"", "'", "‘", "“", "”", "„", "«", "»"]

  /// Second person, the future tense, prediction, health and money claims,
  /// and disability as a metaphor. The text describes the card; it never
  /// addresses the reader or tells what will happen (docs/SPEC.md 6.6 and
  /// docs/content-style-guide.md). "Rider" is never part of a name (ADR-0007).
  private static let forbiddenWords: Set<String> = [
    "you", "your", "yours", "yourself", "you’re", "will", "won’t", "shall", "shalt", "destined", "fated",
    "predict", "predicts", "foretell", "foretells", "guarantee", "guarantees", "guaranteed", "certainly",
    "cure", "cures", "medical", "medicine", "illness", "illnesses", "sickness", "disease",
    "invest", "investment", "investments", "lottery", "winnings",
    "lame", "crippled", "crazy", "insane",
    "rider",
  ]

  /// What the words above miss: the future tense ("’ll" in any contraction),
  /// fortune-telling, health and money claims, and disability as a metaphor.
  private static let forbiddenPhrases = [
    "’ll", "going to", "fortune-telling", "fortune telling", "diagnos", "get rich", "blind to",
  ]

  private static func url() -> URL {
    URL(fileURLWithPath: #filePath)
      .deletingLastPathComponent() // TarotCoreTests
      .deletingLastPathComponent() // Tests
      .deletingLastPathComponent() // ChronoTarotKit
      .deletingLastPathComponent() // Packages
      .deletingLastPathComponent()
      .appending(path: "Decks/base-text.json")
  }

  private static func baseText() throws -> BaseText {
    try BaseText.decode(from: Data(contentsOf: url()))
  }

  private static func entry(_ position: CardPosition) throws -> BaseEntry {
    try #require(baseText().entry(for: position))
  }

  private func prose(of entry: BaseEntry) -> [String] {
    [entry.title, entry.summary, entry.upright, entry.reversed]
  }

  private func words(in text: String) -> [String] {
    text.lowercased().split { !$0.isLetter && $0 != "’" && $0 != "-" }.map(String.init)
  }

  private func sentences(in text: String) -> Int {
    text.replacing("! ", with: ". ").replacing("? ", with: ". ").split(separator: ". ").count
  }
}
