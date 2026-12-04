import Foundation
import Testing
@testable import TarotCore

/// The project's own card text, `Decks/base-text.json`, checked against
/// docs/SPEC.md 6.6, 8.2 and 8.5 and the measurable rules of
/// docs/content-style-guide.md.
///
/// Text arrives a group at a time (ADR-0004), so the file holds exactly the
/// groups in ``drafted``. A pack cannot be validated against it until all 78
/// positions are there; until then this suite is what checks it, running the
/// same ``CardTextRules`` a pack's cards meet.
struct DecksBaseTextTests {
  // MARK: Internal

  @Test
  func `the base text holds exactly the positions of the drafted groups`() throws {
    let base = try Self.baseText()
    let expected = CardPosition.allCases.filter { Self.drafted.contains($0.group) }
    #expect(expected.count == 22)
    #expect(base.entries.keys.sorted { $0.rawValue < $1.rawValue } == expected)
  }

  @Test
  func `each Major Arcana title is the traditional English name in Waite–Smith order`() throws {
    let base = try Self.baseText()
    let titles = CardPosition.allCases.filter { $0.group == .major }.map { base.entry(for: $0)?.title }
    #expect(titles == Self.majorTitles)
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

  /// The limits docs/content-style-guide.md proposes, in characters
  /// (grapheme clusters), which the owner approves with the guide.
  private enum Limit {
    static let title = 20
    static let summary = 40
    static let meaning = 140 ... 280
    static let sentences = 1 ... 3
    static let keyword = 20
  }

  /// The groups whose text has been drafted. Each group's pull request adds
  /// its own (ADR-0004).
  private static let drafted: Set<CardGroup> = [.major]

  private static let positions = CardPosition.allCases.filter { drafted.contains($0.group) }

  private static let majorTitles: [String?] = [
    "The Fool", "The Magician", "The High Priestess", "The Empress", "The Emperor",
    "The Hierophant", "The Lovers", "The Chariot", "Strength", "The Hermit",
    "Wheel of Fortune", "Justice", "The Hanged Man", "Death", "Temperance",
    "The Devil", "The Tower", "The Star", "The Moon", "The Sun",
    "Judgement", "The World",
  ]

  /// Letters, the space, the hyphen and the typographic apostrophe.
  private static let keywordScalars = CharacterSet.lowercaseLetters.union(CharacterSet(charactersIn: " -’"))

  /// Quotation marks of any kind, and the straight apostrophe, which the
  /// guide replaces with ’. Card text never quotes a source.
  private static let forbiddenMarks: Set<Character> = ["\"", "'", "“", "”", "„", "«", "»"]

  /// Second person, prediction, and health and money claims. The text
  /// describes the card; it never addresses the reader or tells what will
  /// happen (docs/SPEC.md 6.6). "Rider" is never part of a name (ADR-0007).
  private static let forbiddenWords: Set<String> = [
    "you", "your", "yours", "yourself", "you’ll", "you’re", "will", "shall", "destined", "fated",
    "predict", "predicts", "foretell", "foretells", "guarantee", "guarantees", "certainly",
    "cure", "cures", "medical", "medicine", "invest", "investment", "investments", "lottery",
    "rider",
  ]

  /// Fortune-telling, and health and money claims beyond the words above
  /// (docs/SPEC.md 6.6).
  private static let forbiddenPhrases = ["fortune-telling", "fortune telling", "diagnos", "get rich"]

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
    text.split(separator: ". ").count
  }
}
