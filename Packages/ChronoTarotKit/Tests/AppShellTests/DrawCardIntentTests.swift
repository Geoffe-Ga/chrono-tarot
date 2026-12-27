import AppIntents
import DeckLibrary
import DeckStore
import DrawFeature
import Foundation
import Journal
import JournalFeature
import Settings
import TarotCore
import Testing
import TestSupport
@testable import AppShell

/// The "Draw a card" intent (FR-SYS-1): it draws through the composition
/// root's own draw service, saves one ordinary entry, answers with the card,
/// and waits on no clock. Every root here is given clocks that fail the test
/// if anything sleeps on them.
@MainActor
@Suite(.timeLimit(.minutes(1)))
struct DrawCardIntentTests {
  // MARK: Internal

  nonisolated static let now = Date(timeIntervalSince1970: 1_800_000_000)

  @Test
  func `the intent is named for what it does`() {
    #expect(DrawCardIntent.title.key == AppShellCopy.drawCardTitle.rawValue)
    #expect(String(localized: DrawCardIntent.title) == "Draw a card")
  }

  // FR-SYS-1: without opening the app. `supportedModes` needs macOS 26, and
  // the package's Mac host may be older, so the watch legs check it.
  #if os(watchOS)
  @Test
  func `the intent runs in the background alone, so it never opens the app`() {
    #expect(DrawCardIntent.supportedModes == .background)
  }
  #endif

  /// The whole path, from the intent to the journal. The seed fixes the card.
  @Test
  func `running the intent draws, saves one ordinary entry, answers with it, and never waits`() async throws {
    let journal = try SwiftDataJournalStore.inMemory()
    let root = try Self.root(journal: journal)
    let dialog = await Self.run(on: root)
    let entries = try await journal.entries()
    let entry = try #require(entries.first)
    #expect(entries.count == 1)
    #expect(entry.id == SequentialIDs.id(1))
    #expect(entry.kind == .ordinary)
    #expect(entry.orientation == .upright, "reversals are off by default (FR-DRAW-3)")
    #expect(entry.drawnAt == Self.now)
    #expect(entry.timeZoneID == "GMT")
    #expect(entry.deckName == "Fixture Deck")
    #expect(entry.note == nil)
    #expect(dialog.contains(AppShellCopy.uprightSaved.rawValue), "the intent answers with the draw's own line")
    #expect(dialog.contains(entry.meaning))
  }

  /// The intent and the interface draw by one set of rules: from one seed,
  /// with reversals on, they turn up the same cards the same way up.
  @Test
  func `the intent draws the cards the interface would, reversals included`() async throws {
    let settings = InMemorySettingsStore()
    await settings.set(.reversals, to: true)
    let spoken = try Self.root(journal: InMemoryJournalStore(), settings: settings)
    let tapped = try Self.root(journal: InMemoryJournalStore(), settings: settings, clock: ImmediateClock())
    for _ in 0 ..< 12 {
      _ = await spoken.intents.draw()
      await tapped.draw.draw()
      await tapped.draw.finishReveal()
    }
    await spoken.journal.load()
    await tapped.journal.load()
    #expect(spoken.journal.entries.count == 12)
    #expect(spoken.journal.entries == tapped.journal.entries)
    #expect(Set(spoken.journal.entries.map(\.orientation)) == [.upright, .reversed])
  }

  @Test
  func `a deck that will not load is said to be why nothing was drawn, and saves nothing`() async {
    let journal = InMemoryJournalStore()
    let root = Self.root(decks: FixtureDeckSource(packs: []), journal: journal)
    let answer = await root.intents.draw()
    #expect(String(localized: answer) == "The deck could not be opened, so no card was drawn. Try again.")
    #expect(await journal.count() == 0)
    #expect(root.intents.savedDraws == 0)
  }

  @Test
  func `over a journal that will not open, the intent says so and counts no save`() async throws {
    let root = try Self.root(journal: CompositionRoot.journal(inContainer: nil))
    let dialog = await Self.run(on: root)
    #expect(dialog.contains(AppShellCopy.uprightUnopenable.rawValue))
    #expect(root.intents.savedDraws == 0)
  }

  /// SPEC 6.1: the root view reloads the Journal whenever its key changes,
  /// so an entry an intent saved behind an open Journal is there on return.
  @Test
  func `a draw by the intent reloads an open Journal, which then lists it`() async throws {
    let root = try Self.root(journal: SwiftDataJournalStore.inMemory())
    root.navigation.selectedArea = .journal
    await root.reloadJournal()
    let before = root.journalReloadKey
    _ = await root.intents.draw()
    #expect(root.journalReloadKey != before)
    await root.reloadJournal()
    #expect(root.journal.entries.map(\.id) == [SequentialIDs.id(1)])
  }

  @Test
  func `a draw by the intent changes nothing on Draw`() async throws {
    let root = try Self.root(journal: InMemoryJournalStore(), clock: ImmediateClock())
    _ = await root.intents.draw()
    #expect(root.draw.revealedCard == nil)
    #expect(root.draw.phase == .idle)

    await root.draw.draw()
    await root.draw.finishReveal()
    let shown = root.draw.revealedCard
    _ = await root.intents.draw()
    #expect(root.draw.revealedCard == shown)
    #expect(root.draw.revealedEntryID == SequentialIDs.id(2), "a note from Draw still goes to the card it shows")
    #expect(root.draw.phase == .revealed)
    #expect(root.draw.savedDraws == 1)
  }

  /// The store holds whichever save comes first until one of the draws has
  /// ended, which can only be the other, so both are in the service at once.
  @Test
  func `a draw by the intent and one by the app at the same time are both saved`() async throws {
    let journal = try SwiftDataJournalStore.inMemory()
    let overlapping = OverlappingJournalStore(wrapping: journal)
    let root = try Self.root(journal: overlapping)
    async let spoken: Void = {
      _ = await root.intents.draw()
      await overlapping.release()
    }()
    async let tapped: Void = {
      await root.draw.draw()
      await overlapping.release()
    }()
    _ = await (spoken, tapped)
    #expect(root.intents.savedDraws == 1)
    #expect(root.draw.saveStatus == .saved)
    #expect(try await Set(journal.entries().map(\.id)) == [SequentialIDs.id(1), SequentialIDs.id(2)])
  }

  /// Guards the tests themselves: the intents of two tests that overlap must
  /// not share the draws set on them, or either could save to the other's
  /// journal.
  @Test
  func `an intent under test draws through its own root, whatever another is set to`() async throws {
    let root = try Self.root(journal: InMemoryJournalStore())
    let other = try Self.root(journal: InMemoryJournalStore())
    let intent = Self.intent(on: root)
    let later = Self.intent(on: other)
    _ = await intent.perform()
    #expect(root.intents.savedDraws == 1)
    #expect(other.intents.savedDraws == 0)
    _ = await later.perform()
    #expect(other.intents.savedDraws == 1)
  }

  /// Run by App Intents' own perform flow, an intent finds the root's draws,
  /// and so its one journal store, in the manager they are registered with.
  @Test
  func `an intent run by the system draws through the root's own services`() async throws {
    let root = try Self.root(journal: SwiftDataJournalStore.inMemory())
    let manager = AppDependencyManager()
    root.registerIntents(with: manager)
    let answer = try await RegisteredDrawsIntent(manager: manager)(donate: false)
    #expect(root.intents.savedDraws == 1)
    await root.reloadJournal()
    let entry = try #require(root.journal.entries.first)
    #expect(answer.hasSuffix(entry.meaning))
  }

  /// The app builds one root, and with it one journal container, before the
  /// system can run an intent, and registers that root's draws. The package
  /// cannot build the app target, so its source is read.
  @Test
  func `the app registers its one root's draws as it starts`() throws {
    let lines = try Repository.sourceLines("App/ChronoTarot Watch App/ChronoTarotApp.swift")
    #expect(lines.count { $0.contains("CompositionRoot.live()") } == 1)
    let start = try #require(lines.firstIndex(of: "init() {"))
    let end = try #require(lines[start...].firstIndex(of: "}"))
    #expect(lines[start ..< end].contains("root.registerIntents(with: .shared)"))
  }

  // MARK: Private

  /// The intent, set to draw through `root`. App Intents keeps what is set in
  /// the intent's dependency manager, so each intent here has one of its own:
  /// on the shared one, tests running at once would draw through each
  /// other's roots.
  private static func intent(on root: CompositionRoot) -> DrawCardIntent {
    let intent = DrawCardIntent(manager: AppDependencyManager())
    intent.draws = root.intents
    return intent
  }

  /// Runs the intent on `root`'s draws, and returns its result as text,
  /// which holds the dialog's key and values.
  private static func run(on root: CompositionRoot) async -> String {
    await String(describing: intent(on: root).perform())
  }

  /// A root over the fixture deck.
  private static func root(
    journal: any JournalStore,
    settings: InMemorySettingsStore = InMemorySettingsStore(),
    clock: any Clock<Duration> = ForbiddenClock(),
  ) throws -> CompositionRoot {
    try root(decks: FixtureDeckSource.fixtures("fixture-deck"), journal: journal, settings: settings, clock: clock)
  }

  /// A root over `decks`, with everything the wearer cannot choose fixed.
  private static func root(
    decks: any DeckSource,
    journal: any JournalStore,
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
      now: { now },
      calendar: calendar,
    )
  }
}
