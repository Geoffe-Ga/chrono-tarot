import Foundation
import Journal
import TarotCore
import Testing
import TestSupport
@testable import JournalFeature

/// SPEC 8.5 in the Journal (#153): an entry of a card its deck prints
/// untitled shows the numeral it saved, and VoiceOver reads the position's
/// name, in its row and in its detail. The entry saves no position name, so
/// the name comes from the entry's deck, found as its rows' art is.
@MainActor
struct JournalSpokenTitleTests {
  // MARK: Internal

  @Test
  func `an untitled card's entry shows its numeral and reads its position's name`() async throws {
    #expect(Self.deathPosition.rawValue == "major.13")
    #expect(Self.strengthPosition.rawValue == "major.08")
    let model = try await Self.loaded(holding: [Self.death])
    #expect(model.spokenTitle(of: Self.death) == "Title major.13")
    let detail = try #require(model.detail(for: Self.death.id, locale: Self.posix))
    #expect(detail.entry.cardTitle == "XIII")
    #expect(detail.spokenTitle == "Title major.13")
    #expect(detail.accessibilityLabel(format: Self.format) == "Title major.13, \(Self.upright), Fixture Deck")
    #expect(!detail.accessibilityLabel.contains("XIII"))
    let row = JournalRow(entry: Self.death, spokenTitle: model.spokenTitle(of: Self.death), thumbnail: nil, time: "")
    #expect(row.accessibilityLabel(format: Self.format) == "Title major.13, \(Self.upright), Fixture Deck")
    #expect(!row.accessibilityLabel.contains("XIII"))
  }

  /// A titled card's entry reads the title it saved, which is the title it
  /// shows, even where the deck has renamed the card since (FR-JRN-10).
  @Test
  func `a titled card's entry reads the title it saved, as it shows it`() async throws {
    let strength = JournalEntry.fixture(id: SequentialIDs.id(2), position: Self.strengthPosition, cardTitle: "Strength")
    let model = try await Self.loaded(holding: [strength])
    #expect(model.spokenTitle(of: strength) == "Strength")
    #expect(model.detail(for: strength.id, locale: Self.posix)?.spokenTitle == "Strength")
  }

  /// An entry whose saved name is not the numeral its deck shows now was
  /// not saved untitled, so it reads the name it saved.
  @Test
  func `an entry saved under a title reads it, though its deck now prints the card untitled`() async throws {
    let titled = JournalEntry.fixture(id: SequentialIDs.id(3), position: Self.deathPosition, cardTitle: "La Mort")
    let model = try await Self.loaded(holding: [titled])
    #expect(model.spokenTitle(of: titled) == "La Mort")
  }

  /// Without its deck the Journal cannot tell an untitled card from a
  /// titled one, so it reads the name the entry saved.
  @Test
  func `an entry whose deck cannot be found reads the name it saved`() async throws {
    let gone = JournalEntry.fixture(
      id: SequentialIDs.id(4),
      position: Self.deathPosition,
      cardTitle: "XIII",
      deckID: "gone",
    )
    let model = try await Self.loaded(holding: [gone])
    #expect(model.spokenTitle(of: gone) == "XIII")
  }

  @Test
  func `before its deck is found an entry reads the name it saved`() async throws {
    let model = try await JournalModels.model(JournalModels.store(holding: [Self.death]))
    await model.load(findingArt: false)
    #expect(model.spokenTitle(of: Self.death) == "XIII")
    await model.load()
    #expect(model.spokenTitle(of: Self.death) == "Title major.13")
  }

  /// Each surface reads the spoken title: the list builds each row with it,
  /// and the row and detail's heading read the label built from it (#153).
  @Test
  func `the list, the row and detail's heading read the spoken title to VoiceOver`() throws {
    let sources = "Packages/ChronoTarotKit/Sources/JournalFeature"
    let list = try Repository.sourceLines("\(sources)/JournalView.swift")
    #expect(list.contains("spokenTitle: model.spokenTitle(of: entry),"))
    let row = try Repository.sourceLines("\(sources)/JournalRow.swift")
    let name = try #require(row.firstIndex(of: "Text(verbatim: entry.cardTitle)"))
    // Among the name's modifiers, before the next view begins.
    let modifiers = row[(name + 1)...].prefix { $0.hasPrefix(".") }
    #expect(
      modifiers.contains(".accessibilityLabel(Text(verbatim: accessibilityLabel))"),
      "the row must read its label",
    )
    let detail = try Repository.sourceLines("\(sources)/JournalEntryDetailView.swift")
    let heading = (
      "Text(verbatim: detail.entry.cardTitle)",
      ".accessibilityLabel(Text(verbatim: detail.accessibilityLabel))",
    )
    #expect(zip(detail, detail.dropFirst()).contains { $0 == heading }, "the heading must read its label")
  }

  // MARK: Private

  /// The catalog's English format, given explicitly: Xcode 26.3 leaves the
  /// catalog uncompiled on the Mac, where the format would be its key.
  private static let format = "%1$@, %2$@, %3$@"

  private static let posix = Locale(identifier: "en_US_POSIX")

  /// The orientation's line as the host reads it.
  private static let upright = JournalCopy.upright.string

  /// The fixture deck's untitled Death, saved as the numeral it shows.
  private static let death = JournalEntry.fixture(position: deathPosition, cardTitle: "XIII")

  /// `major.13`: the positions run in order, the majors first.
  private static let deathPosition = CardPosition.allCases[13]

  /// `major.08`.
  private static let strengthPosition = CardPosition.allCases[8]

  /// A model holding `entries`, loaded with their decks' art.
  private static func loaded(holding entries: [JournalEntry]) async throws -> JournalModel {
    let model = try await JournalModels.model(JournalModels.store(holding: entries))
    await model.load()
    return model
  }
}
