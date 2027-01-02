import Foundation
import TarotCore
import Testing
import TestSupport
@testable import JournalFeature

/// The Journal area's words come from JournalFeature's own String Catalog
/// (NFR-7, docs/adr/0019), and the catalog holds exactly the lines it uses.
struct JournalCopyTests {
  // MARK: Internal

  @Test
  func `the catalog holds exactly the lines the Journal uses, each explained for translators`() throws {
    let catalog = try Self.catalog()
    #expect(catalog.sourceLanguage == "en")
    #expect(Set(catalog.english.keys) == Set(JournalCopy.allCases.map(\.rawValue)))
    for line in JournalCopy.allCases {
      #expect(!(catalog.comments[line.rawValue] ?? "").isEmpty, "\(line.rawValue) needs a comment for translators")
    }
  }

  @Test
  func `the catalog's English is the wording drafted for the owner's review`() throws {
    let english = try Self.catalog().english
    #expect(english == Dictionary(uniqueKeysWithValues: Self.drafted.map { ($0.key.rawValue, $0.value) }))
  }

  /// Where the build compiled the catalog into the module's bundle, each line
  /// must resolve to its English: on the watch legs, and on the Mac host with
  /// Xcode 27.2, which CI uses. Xcode 26.3's SwiftPM copies the catalog in
  /// uncompiled, so there the bundle must hold the catalog itself, unchanged.
  /// Either way the module ships its words, and nothing else.
  @Test
  func `the module's bundle carries the catalog, compiled or as written`() throws {
    let source = try Data(contentsOf: Self.catalogURL)
    if JournalCopy.bundle.url(forResource: "Localizable", withExtension: "strings") != nil {
      let english = try Self.catalog().english
      for line in JournalCopy.allCases where Self.plurals[line] == nil {
        #expect(line.string == english[line.rawValue], "\(line.rawValue) should resolve from the compiled catalog")
      }
      #expect(JournalCopy.confirmDeleteSelected.counting(3) == "Delete 3 entries?")
      #expect(JournalCopy.confirmDeleteAll.counting(120) == "Delete all 120 entries? This can't be undone.")
      #expect(JournalCopy.confirmDeleteAll.counting(1) == "Delete 1 entry? This can't be undone.")
      #expect(JournalCopy.noteRemaining.counting(1) == "1 character left")
    } else {
      let shipped = try #require(
        JournalCopy.bundle.url(forResource: "Localizable", withExtension: "xcstrings"),
        "JournalFeature's bundle holds neither the compiled catalog nor the catalog",
      )
      #expect(try Data(contentsOf: shipped) == source)
    }
  }

  @Test
  func `the counts are plurals, one or many, each worded as drafted`() throws {
    let catalogued = try Self.catalog().plurals
    #expect(catalogued == Dictionary(uniqueKeysWithValues: Self.plurals.map { ($0.key.rawValue, $0.value) }))
  }

  /// The issue's examples, laid out by the plurals' formats for the locale
  /// (NFR-7): three selected, and 120 in all.
  @Test
  func `a count is laid out by its plural's format`() throws {
    let catalogued = try Self.catalog().plurals
    let selected = try #require(catalogued[JournalCopy.confirmDeleteSelected.rawValue]?["other"])
    let all = try #require(catalogued[JournalCopy.confirmDeleteAll.rawValue]?["other"])
    #expect(JournalCopy.confirmDeleteSelected.counting(3, format: selected) == "Delete 3 entries?")
    #expect(JournalCopy.confirmDeleteAll.counting(120, format: all) == "Delete all 120 entries? This can't be undone.")
  }

  /// Each phase's key is made from its raw value, which is not translated.
  @Test(arguments: MoonPhase.allCases)
  func `each moon phase has its own line, keyed by its raw value`(phase: MoonPhase) {
    #expect(JournalCopy.moonPhase(phase).rawValue == "journal.moonPhase.\(phase.rawValue)")
  }

  // MARK: Private

  /// A catalog's source language, and each key's comment and English.
  private struct CatalogLines {
    let sourceLanguage: String?
    let comments: [String: String]
    let english: [String: String]
    let plurals: [String: [String: String]]
  }

  /// JournalFeature's catalog as written in the repository.
  private static let catalogURL = Repository.root
    .appending(path: "Packages/ChronoTarotKit/Sources/JournalFeature/Localizable.xcstrings")

  /// The English wording. The orientations match Draw's, so a card reads
  /// the same way in both areas (owner ruling 3 on #29).
  private static let drafted: [JournalCopy: String] = [
    .dailyEntryLabel: "%1$@, %2$@, %3$@, card of the day, %4$@",
    .newMoon: "New Moon",
    .waxingCrescent: "Waxing Crescent",
    .firstQuarter: "First Quarter",
    .waxingGibbous: "Waxing Gibbous",
    .fullMoon: "Full Moon",
    .waningGibbous: "Waning Gibbous",
    .lastQuarter: "Last Quarter",
    .waningCrescent: "Waning Crescent",
    .artUnavailable: "Card art unavailable",
    .enlargeArt: "Enlarge Card",
    .meaningHeading: "Meaning when drawn",
    .noteHeading: "Note",
    .loadFailed: "The journal could not be read",
    .unopenable: "Your journal couldn't be opened. It hasn't been changed.",
    .pageFailed: "Older draws could not be loaded",
    .empty: "Draw a card and it appears here",
    .entryLabel: "%1$@, %2$@, %3$@",
    .upright: "Upright",
    .reversed: "Reversed",
    .cancel: "Cancel",
    .delete: "Delete",
    .deleteAll: "Delete All",
    .confirmDeleteAll: "Delete all %lld entries? This can't be undone.",
    .confirmDeleteSelected: "Delete %lld entries?",
    .deleteEntry: "Delete Entry",
    .countFailed: "The entries could not be counted, so nothing was deleted",
    .deleteFailed: "The entries could not be deleted",
    .deleteSelected: "Delete %lld Entries",
    .addNote: "Add Note",
    .deleteNote: "Delete Note",
    .editNote: "Edit Note",
    .noteEntryGone: "This entry no longer exists",
    .noteField: "Note",
    .noteFieldHint: "Up to 500 characters",
    .noteRemaining: "%lld characters left",
    .saveNote: "Save",
    .noteSaveFailed: "The note could not be saved",
    .noteShortened: "Only the first 500 characters are kept",
    .select: "Select",
    .selectAll: "Select All",
    .selectAllFailed: "The entries could not be selected",
    .selectDone: "Done",
    .deselectAll: "Deselect All",
  ]

  /// The lines that are plurals, with their one and other forms (NFR-7).
  private static let plurals: [JournalCopy: [String: String]] = [
    .confirmDeleteAll: [
      "one": "Delete %lld entry? This can't be undone.",
      "other": "Delete all %lld entries? This can't be undone.",
    ],
    .confirmDeleteSelected: ["one": "Delete %lld entry?", "other": "Delete %lld entries?"],
    .deleteSelected: ["one": "Delete %lld Entry", "other": "Delete %lld Entries"],
    .noteRemaining: ["one": "%lld character left", "other": "%lld characters left"],
  ]

  /// What JournalFeature's catalog holds. A plural's English is its
  /// "other" form.
  private static func catalog() throws -> CatalogLines {
    let json = try JSONSerialization.jsonObject(with: Data(contentsOf: catalogURL))
    let root = try #require(json as? [String: Any])
    let strings = try #require(root["strings"] as? [String: [String: Any]])
    let comments = strings.compactMapValues { $0["comment"] as? String }
    let forms = strings
      .mapValues { entry in
        let localizations = entry["localizations"] as? [String: [String: Any]]
        let variations = localizations?["en"]?["variations"] as? [String: [String: [String: [String: String]]]]
        return (variations?["plural"] ?? [:]).compactMapValues { $0["stringUnit"]?["value"] }
      }
      .filter { !$0.value.isEmpty }
    let english = strings.compactMapValues { entry -> String? in
      let localizations = entry["localizations"] as? [String: [String: Any]]
      let unit = localizations?["en"]?["stringUnit"] as? [String: String]
      return unit?["value"]
    }
    .merging(forms.compactMapValues { $0["other"] }) { single, _ in single }
    return CatalogLines(
      sourceLanguage: root["sourceLanguage"] as? String,
      comments: comments,
      english: english,
      plurals: forms,
    )
  }
}
