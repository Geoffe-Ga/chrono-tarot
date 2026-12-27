import DeckLibrary
import DeckStore
import DrawFeature
import Foundation
import Journal
import Settings
import Testing
import TestSupport
@testable import AppShell

/// The App Shortcuts (FR-SYS-3): one for each intent, with phrases Siri
/// accepts, all of them in the catalog the system reads phrases from, and
/// told of the deck whose cards they can name.
@MainActor
struct ChronoTarotShortcutsTests {
  // MARK: Internal

  @Test
  func `there is one shortcut for each intent`() throws {
    let intents = try Self.source().filter { $0.hasPrefix("intent: ") }
    #expect(intents == ["intent: DrawCardIntent(),", "intent: LookUpCardIntent(),"])
  }

  /// Apple refuses a phrase without the app's name, and allows one parameter.
  @Test
  func `every phrase names the app once, and at most one card`() throws {
    let phrases = try Self.phrases().flatMap(\.self)
    #expect(phrases.count == 8)
    #expect(Set(phrases).count == phrases.count)
    for phrase in phrases {
      let tokens = phrase.matches(of: /\$\{([^}]*)\}/).map { String($0.1) }
      #expect(tokens.count { $0 == "applicationName" } == 1, "\(phrase)")
      #expect(tokens.filter { $0 != "applicationName" }.allSatisfy { $0 == "card" }, "\(phrase)")
      #expect(tokens.count <= 2, "\(phrase)")
    }
  }

  /// The issue's example, and one phrase that names no card, for which Siri
  /// asks.
  @Test
  func `a card can be looked up by name, or asked for with none`() throws {
    let lookUp = try #require(Self.phrases().last)
    #expect(lookUp.contains("What does the ${card} mean in ${applicationName}"))
    #expect(lookUp.contains { !$0.contains("${card}") })
  }

  /// A phrase in the code and not in the catalog could never be translated.
  /// The catalog groups each shortcut's phrases under its first, as Xcode
  /// writes them.
  @Test
  func `the app's phrase catalog holds exactly these phrases, each explained for translators`() throws {
    let url = Repository.root.appending(path: "App/ChronoTarot Watch App/AppShortcuts.xcstrings")
    let json = try JSONSerialization.jsonObject(with: Data(contentsOf: url))
    let root = try #require(json as? [String: Any])
    #expect(root["sourceLanguage"] as? String == "en")
    let strings = try #require(root["strings"] as? [String: [String: Any]])
    var listed: [String: [String]] = [:]
    for (key, entry) in strings {
      #expect(!(entry["comment"] as? String ?? "").isEmpty, "\(key) needs a comment for translators")
      let localizations = entry["localizations"] as? [String: [String: [String: Any]]]
      listed[key] = localizations?["en"]?["stringSet"]?["values"] as? [String]
    }
    let written = try Self.phrases()
    #expect(try listed == Dictionary(uniqueKeysWithValues: written.map { try (#require($0.first), $0) }))
  }

  /// The shortcuts carry the intents' own names. App Intents takes no bundle
  /// for them, so they come from the app's catalog, and the two must agree.
  @Test
  func `the app's own catalog holds the shortcuts' titles, worded as the intents'`() throws {
    let app = try Self.english("App/ChronoTarot Watch App/Localizable.xcstrings")
    let intents = try Self.english("Packages/ChronoTarotKit/Sources/AppShell/Localizable.xcstrings")
    let titles = [AppShellCopy.drawCardTitle.rawValue, AppShellCopy.lookUpCardTitle.rawValue]
    #expect(app == intents.filter { titles.contains($0.key) })
    #expect(try Self.source().filter { $0.hasPrefix("shortTitle: ") } == titles.map { key in
      "shortTitle: LocalizedStringResource(\"\(key)\", defaultValue: \"\(app[key] ?? "")\"),"
    })
  }

  /// The refresh makes the system read the deck, so before Draw has read it
  /// the refresh would use up a failure meant for Draw (QE-8).
  @Test
  func `the phrases' cards are refreshed once Draw has read the deck, and not before`() async throws {
    let root = try Self.root(FixtureDeckSource.fixtures("fixture-deck"))
    var refreshes = 0
    #expect(!root.shortcutsKey.deckRead)
    root.refreshShortcuts { refreshes += 1 }
    #expect(refreshes == 0)
    await root.draw.loadDeck()
    #expect(root.shortcutsKey.deckRead)
    root.refreshShortcuts { refreshes += 1 }
    #expect(refreshes == 1)
  }

  @Test
  func `a deck that will not open refreshes nothing`() async {
    let root = Self.root(FixtureDeckSource(packs: []))
    await root.draw.loadDeck()
    var refreshes = 0
    root.refreshShortcuts { refreshes += 1 }
    #expect(refreshes == 0)
  }

  /// The app target makes the call, so its source is read.
  @Test
  func `the app refreshes the phrases' cards once Draw has read the deck and when another is active`() throws {
    let lines = try Repository.sourceLines("App/ChronoTarot Watch App/ChronoTarotApp.swift")
    let task = try #require(Repository.block(startingWith: ".task(id: root.shortcutsKey) {", in: lines))
    #expect(task.contains("root.refreshShortcuts(with: ChronoTarotShortcuts.updateAppShortcutParameters)"))
  }

  // MARK: Private

  /// The provider's source: the package cannot build the app target, and an
  /// `AppShortcut` gives a test none of its phrases.
  private static func source() throws -> [String] {
    try Repository.sourceLines("App/ChronoTarot Watch App/ChronoTarotShortcuts.swift")
  }

  /// Each shortcut's phrases, as the source writes them and with the
  /// catalog's placeholders.
  private static func phrases() throws -> [[String]] {
    try source()
      .split { !$0.hasPrefix("\"") }
      .map { block in
        block.map { line in
          line.trimmingCharacters(in: CharacterSet(charactersIn: "\","))
            .replacing(#"\(.applicationName)"#, with: "${applicationName}")
            .replacing(#"\(\.$card)"#, with: "${card}")
        }
      }
      .filter { $0.contains { $0.contains("${") } }
  }

  /// Each key of the catalog at `path`, and its English.
  private static func english(_ path: String) throws -> [String: String] {
    let json = try JSONSerialization.jsonObject(with: Data(contentsOf: Repository.root.appending(path: path)))
    let strings = try #require((json as? [String: Any])?["strings"] as? [String: [String: Any]])
    return strings.compactMapValues { entry in
      let localizations = entry["localizations"] as? [String: [String: [String: String]]]
      return localizations?["en"]?["stringUnit"]?["value"]
    }
  }

  private static func root(_ decks: any DeckSource) -> CompositionRoot {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = .gmt
    return CompositionRoot(
      generator: SeededGenerator(seed: 7),
      deckSource: decks,
      entitlements: FreeDeckEntitlementProvider(),
      journal: InMemoryJournalStore(),
      settings: InMemorySettingsStore(),
      clock: ForbiddenClock(),
      turnClock: ForbiddenClock(),
      makeID: SequentialIDs().next,
      timeZone: { .gmt },
      now: { Date(timeIntervalSince1970: 0) },
      calendar: calendar,
    )
  }
}
