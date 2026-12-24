import AppIntents
import DeckLibrary
import DeckStore
import DrawFeature
import Foundation
import Journal
import ReferenceFeature
import Settings
import Testing
import TestSupport
@testable import AppShell

/// The "Look up a card" intent (FR-SYS-2): it answers with the card's upright
/// meaning in the active deck, and leaves the journal and every screen as
/// they were. Every root here is given clocks that fail the test if anything
/// sleeps on them.
@MainActor
struct LookUpCardIntentTests {
  // MARK: Internal

  @Test
  func `the intent is named for what it does`() {
    #expect(LookUpCardIntent.title.key == AppShellCopy.lookUpCardTitle.rawValue)
    #expect(String(localized: LookUpCardIntent.title) == "Look up a card")
  }

  /// App Intents gives a test neither line back, so the source is read.
  @Test
  func `the wearer is asked which card when none is named`() throws {
    let lines = try Repository.sourceLines("Packages/ChronoTarotKit/Sources/AppShell/Intents/LookUpCardIntent.swift")
    let asked = try #require(lines.firstIndex(of: "requestValueDialog: IntentDialog(LocalizedStringResource("))
    #expect(lines[asked + 1] == "\"\(AppShellCopy.whichCard.rawValue)\",")
    #expect(lines[asked + 2] == "defaultValue: \"Which card?\",")
  }

  #if os(watchOS)
  @Test
  func `the intent runs in the background alone, so it never opens the app`() {
    #expect(LookUpCardIntent.supportedModes == .background)
  }
  #endif

  /// The issue's example: the meaning of the Three of Swords, upright.
  @Test
  func `a card is answered with its name and its upright meaning`() async throws {
    let answer = try await Self.lookups().meaning(ofCard: "swords.03")
    #expect(String(localized: answer) == "Title swords.03, upright. Upright meaning for swords.03.")
  }

  /// The deck's own title and text, not the base text's.
  @Test
  func `the deck's own words are the ones answered`() async throws {
    let lookups = try Self.lookups()
    #expect(await String(localized: lookups.meaning(ofCard: "major.08"))
      == "La Force, upright. Upright meaning for major.08.")
    #expect(await String(localized: lookups.meaning(ofCard: "cups.02"))
      == "Title cups.02, upright. Fixture upright meaning for cups.02.")
  }

  /// SPEC 8.5: the fixture deck prints major.13 untitled, numbered XIII.
  @Test
  func `an untitled card is named as VoiceOver names it, never by its numeral`() async throws {
    let answer = try await Self.lookups().meaning(ofCard: "major.13")
    #expect(String(localized: answer) == "Title major.13, upright. Upright meaning for major.13.")
  }

  @Test
  func `running the intent answers for the card it was given`() async throws {
    let dialog = try await Self.run("swords.03", on: Self.root())
    #expect(dialog.contains(AppShellCopy.lookedUp.rawValue))
    #expect(dialog.contains("Upright meaning for swords.03."))
  }

  @Test
  func `a deck that will not open is said to be why the card was not looked up`() async {
    let root = Self.root(decks: FixtureDeckSource(packs: []))
    #expect(await Self.run("swords.03", on: root).contains(AppShellCopy.lookUpDeckFailed.rawValue))
    #expect(await String(localized: root.lookups.meaning(ofCard: "swords.03"))
      == "The deck could not be opened, so the card could not be looked up. Try again.")
  }

  /// No deck can lose a position, so only an identifier from another version
  /// of the app can name no card.
  @Test(arguments: ["major.99", "swords.3", "", "waite-smith-1909/swords.03"])
  func `a saved card this version does not know is said to be gone`(id: String) async throws {
    #expect(try await String(localized: Self.lookups().meaning(ofCard: id))
      == "That card is no longer in ChronoTarot. Choose another card.")
  }

  @Test
  func `a lookup draws nothing, saves nothing and changes nothing on any screen`() async throws {
    let journal = InMemoryJournalStore()
    let settings = InMemorySettingsStore()
    let root = try Self.root(journal: journal, settings: settings, clock: ImmediateClock())
    await root.draw.draw()
    await root.draw.finishReveal()
    root.navigation.selectedArea = .reference
    await root.reloadJournal()
    await root.pageChanged()
    let shown = root.draw.revealedCard
    let entries = await journal.entries()
    let keys = (root.journalReloadKey, root.pageKey, root.shortcutsDeck)

    _ = await Self.run("swords.03", on: root)

    #expect(await journal.entries() == entries)
    #expect(entries.count == 1)
    #expect(root.intents.savedDraws == 0)
    #expect(root.draw.revealedCard == shown)
    #expect(root.draw.phase == .revealed)
    #expect(root.journalReloadKey == keys.0)
    #expect(root.pageKey == keys.1)
    #expect(root.shortcutsDeck == keys.2)
    #expect(root.navigation.selectedArea == .reference)
    #expect(root.reference.recentRows.isEmpty, "a lookup by voice is not a card viewed in Reference")
  }

  /// The lookup reads the library Draw reads, so the packs are read once.
  @Test
  func `a lookup shares the root's one deck library`() async throws {
    let source = try CountingDeckSource(wrapping: FixtureDeckSource.fixtures("fixture-deck"))
    let root = Self.root(decks: source)
    await root.draw.loadDeck()
    _ = await Self.run("swords.03", on: root)
    #expect(await source.loads == 1)
  }

  /// Run by App Intents' own perform flow, an intent finds the root's lookups
  /// in the manager they are registered with.
  @Test
  func `an intent run by the system looks up through what the root registered`() async throws {
    let manager = AppDependencyManager()
    try Self.root().registerIntents(with: manager)
    let answer = try await RegisteredLookupsIntent(manager: manager)(donate: false)
    #expect(answer == "La Force, upright. Upright meaning for major.08.")
  }

  // MARK: Private

  private static func lookups() throws -> IntentLookups {
    try root().lookups
  }

  /// Runs the intent for the card at `id` on `root`'s lookups, and returns
  /// its result as text, which holds the dialog's key and values.
  private static func run(_ id: String, on root: CompositionRoot) async -> String {
    let intent = LookUpCardIntent(manager: AppDependencyManager())
    intent.lookups = root.lookups
    intent.card = await root.lookups.cards(withIDs: [id])[0]
    return await String(describing: intent.perform())
  }

  private static func root(
    journal: any JournalStore = InMemoryJournalStore(),
    settings: InMemorySettingsStore = InMemorySettingsStore(),
    clock: any Clock<Duration> = ForbiddenClock(),
  ) throws -> CompositionRoot {
    try root(
      decks: FixtureDeckSource.fixtures("fixture-deck"),
      journal: journal,
      settings: settings,
      clock: clock,
    )
  }

  private static func root(
    decks: any DeckSource,
    journal: any JournalStore = InMemoryJournalStore(),
    settings: InMemorySettingsStore = InMemorySettingsStore(),
    clock: any Clock<Duration> = ForbiddenClock(),
  ) -> CompositionRoot {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = .gmt
    return CompositionRoot(
      generator: SeededGenerator(seed: 7),
      deckSource: decks,
      entitlements: FreeDeckEntitlementProvider(),
      journal: journal,
      settings: settings,
      clock: clock,
      turnClock: clock,
      makeID: SequentialIDs().next,
      timeZone: { .gmt },
      now: { Date(timeIntervalSince1970: 0) },
      calendar: calendar,
    )
  }
}
