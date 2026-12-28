#if DEBUG
import DeckLibrary
import DecksFeature
import DeckStore
import DrawFeature
import Foundation
import Journal
import JournalFeature
import ReferenceFeature
import Settings
import Testing
import TestSupport
@testable import AppShell

/// What each Debug launch hook changes in the app `live(arguments:)` builds
/// (QE-8, re: #195). `DebugLaunchHooksTests` checks each hook on its own;
/// these check that the app reads it from the arguments it was launched
/// with, so a launch that dropped them would fail here and not only in the
/// UI tests.
///
/// Every launch here is handed a journal on disk of its own, an
/// `UnavailableJournalStore` no hook builds, so a launch that lost its
/// arguments fails at once rather than opening, or waiting on, the App
/// Group container of the machine running the tests.
///
/// Every root is handed a settings suite of its own, named for this test
/// and removed when it ends, so no launch here writes the App Group's
/// settings defaults of the machine running the tests, and no test reads
/// what another left behind (#206).
@MainActor
final class LiveLaunchTests {
  // MARK: Lifecycle

  deinit {
    UserDefaults(suiteName: settingsSuite)?.removePersistentDomain(forName: settingsSuite)
  }

  // MARK: Internal

  @Test
  func `a launch with no other hook builds the app's own parts`() async throws {
    let launch = Self.launch(Self.inMemory)
    #expect(launch.deckSource is BundleDeckSource)
    #expect(launch.turnClock is ContinuousClock)
    #expect(!launch.reducesMotion)
    #expect(launch.opensOn == .draw)
    #expect(launch.journal is SwiftDataJournalStore)
    #expect(try await launch.journal.entries().isEmpty)
  }

  @Test
  func `the failing-deck argument makes the deck source fail its first read`() {
    let launch = Self.launch(Self.inMemory + [DebugLaunchHooks.failFirstDeckLoad])
    #expect(launch.deckSource is FailFirstReadDeckSource)
  }

  @Test
  func `the hold argument holds the card's turn`() {
    let launch = Self.launch(Self.inMemory + [DebugLaunchHooks.holdReveal])
    #expect(launch.turnClock is HeldClock<ContinuousClock>)
  }

  /// And without it the wearer has bought nothing, as in every Release build
  /// (docs/adr/0030).
  @Test
  func `the owning argument gives the wearer the premium test deck`() async {
    #expect(await Self.launch(Self.inMemory).entitlements.ownedDecks(among: []) == .known([]))
    let owning = Self.launch(Self.inMemory + [DebugLaunchHooks.ownPremiumTestDeck])
    #expect(await owning.entitlements.ownedDecks(among: []) == .known(["premium-test"]))
  }

  /// Release compiles the hooks out, so no host test can launch it. Its one
  /// line is pinned here, the provider's rules have tests of their own, and
  /// the archive guard proves the fake is not in the binary.
  @Test
  func `a Release launch owns what the App Store says`() throws {
    let lines = try Repository.sourceLines("Packages/ChronoTarotKit/Sources/AppShell/Live/CompositionRoot+Live.swift")
    let release = try #require(lines.firstIndex(of: "#else"))
    let end = try #require(lines[release...].firstIndex(of: "#endif"))
    #expect(lines[release ..< end]
      .contains("self.entitlements = StoreKitEntitlementProvider(storefront: StoreKitStorefront())"))
    #expect(lines.count { $0.contains("entitlements = ") } == 2, "one for Debug and one for Release")
  }

  @Test
  func `the reduce-motion argument turns Reduce Motion on`() {
    #expect(Self.launch(Self.inMemory + [DebugLaunchHooks.reduceMotion]).reducesMotion)
  }

  /// Each launch's journal is its own, in memory: what one saves, the
  /// next never sees, as it would in a journal on disk.
  @Test
  func `the in-memory argument gives each launch an empty journal of its own`() async throws {
    let first = Self.launch(Self.inMemory)
    try await first.journal.append(JournalEntry.fixture(id: SequentialIDs.id(1)))
    let second = Self.launch(Self.inMemory)
    #expect(second.journal is SwiftDataJournalStore)
    #expect(try await first.journal.entries().count == 1)
    #expect(try await second.journal.entries().isEmpty)
  }

  @Test
  func `the reversed-entry argument opens the journal holding its fixtures`() async throws {
    let launch = Self.launch([Self.app, DebugLaunchHooks.reversedJournalEntry])
    #expect(try await launch.journal.entries() == DebugLaunchHooks.reversedJournalFixtures)
  }

  /// The root is built from what the arguments chose: Reduce Motion is
  /// the root's own, and the journal is the one the Journal area lists.
  @Test
  func `the root the app runs on is built from the arguments it is launched with`() async {
    #expect(root(Self.inMemory + [DebugLaunchHooks.reduceMotion]).reducesMotion)
    #expect(!root(Self.inMemory).reducesMotion)

    let reversed = root([Self.app, DebugLaunchHooks.reversedJournalEntry])
    await reversed.journal.load()
    // The Journal lists newest first, so the reversed entry leads.
    #expect(reversed.journal.entries == DebugLaunchHooks.reversedJournalFixtures.reversed())
  }

  /// The page the app opens on is the root's own from the start, before any
  /// view is on screen, so the root view's first load is that page's.
  @Test(arguments: [("reference", Area.reference), ("draw", .draw), ("journal", .journal)])
  func `the open-on argument opens the root on the page it names`(name: String, area: Area) {
    let arguments = Self.inMemory + [DebugLaunchHooks.openOn, name]
    #expect(root(arguments).navigation.selectedArea == area)
  }

  @Test
  func `a launch without the open-on argument, or with a page it does not know, opens on Draw`() {
    #expect(root(Self.inMemory).navigation.selectedArea == .draw)
    #expect(root(Self.inMemory + [DebugLaunchHooks.openOn, "settings"]).navigation.selectedArea == .draw)
  }

  /// Opening on a page is the state a swipe to it leaves: both load keys
  /// are the same, and the loads the root view runs on them are keyed on
  /// nothing else, so a UI test that opens on a page loads what one that
  /// swiped there would (#217).
  @Test(arguments: [("reference", Area.reference), ("journal", .journal)])
  func `opening on a page runs the loads a swipe to it runs`(name: String, area: Area) async {
    let prefilled = [Self.app, DebugLaunchHooks.reversedJournalEntry]
    let opened = root(prefilled + [DebugLaunchHooks.openOn, name])
    let swiped = root(prefilled)
    await swiped.reloadJournal()
    await swiped.pageChanged()
    swiped.navigation.selectedArea = area
    #expect(opened.pageKey == swiped.pageKey)
    #expect(opened.journalReloadKey == swiped.journalReloadKey)

    for root in [opened, swiped] {
      await root.reloadJournal()
      await root.pageChanged()
    }
    #expect(opened.journal.entries == DebugLaunchHooks.reversedJournalFixtures.reversed())
    #expect(opened.journal.entries == swiped.journal.entries)
    #expect(opened.reference.status == swiped.reference.status)
    #expect((opened.reference.status == .loading) == (area != .reference), "only Reference's page reads the deck")
    #expect(!opened.draw.isOnScreen)
    #expect(!swiped.draw.isOnScreen)
  }

  /// The root keeps its settings in the suite it is handed, and the App
  /// Group's settings defaults are as they were before it launched: a
  /// launch that opened them instead writes the wearer's setting there, and
  /// fails here. Whatever such a launch wrote is put back, so even a
  /// failing run leaves the machine's App Group defaults as it found them.
  @Test
  func `the root keeps its settings in the suite it is handed, never the App Group's`() async throws {
    let appGroup = try #require(UserDefaults(suiteName: CompositionRoot.appGroup))
    let before = appGroup.persistentDomain(forName: CompositionRoot.appGroup) ?? [:]
    defer { Self.restore(appGroup, to: before) }

    let settings = root(Self.inMemory).settings
    await settings.load()
    let flipped = !settings.isOn(.reversals)
    settings.change(.reversals, to: flipped)
    await settings.save()

    let own = try #require(UserDefaults(suiteName: settingsSuite))
    #expect(own.object(forKey: Setting.reversals.rawValue) as? Bool == flipped, "the setting went elsewhere")
    let after = appGroup.persistentDomain(forName: CompositionRoot.appGroup) ?? [:]
    #expect(Self.described(after) == Self.described(before), "the launch wrote the App Group's settings defaults")
  }

  /// The app itself, which hands in no suite, keeps its settings in the App
  /// Group's defaults (DATA-5). No host test may open them, so the default
  /// is pinned from the source; AppGroupUITests checks the suite on the
  /// watch simulator.
  @Test
  func `the app keeps its settings in the App Group's defaults`() throws {
    let lines = try Repository.sourceLines("Packages/ChronoTarotKit/Sources/AppShell/Live/CompositionRoot+Live.swift")
    #expect(lines.contains("settingsSuite: String = appGroup,"))
    #expect(lines.contains("settings: liveSettings(suite: settingsSuite),"))
    #expect(CompositionRoot.appGroup == "group.com.creekmasons.ChronoTarot")
  }

  /// About names the version the app was built as, read from the bundle in
  /// `Live/` and nowhere else.
  @Test
  func `the version About shows is the one in the app's Info.plist, and none if that has none`() throws {
    let bundle = try Self.bundle(version: "9.8.7")
    defer { Self.remove(bundle) }
    #expect(root(Self.inMemory, bundle: bundle).about.version == "9.8.7")

    let unnamed = try Self.bundle(version: nil)
    defer { Self.remove(unnamed) }
    #expect(root(Self.inMemory, bundle: unnamed).about.version == nil)
  }

  // MARK: Private

  /// The program's own name, which the arguments always start with.
  private static let app = "ChronoTarot"

  /// A launch with its journal in memory and no other hook.
  private static let inMemory = [app, DebugLaunchHooks.inMemoryJournal]

  /// This test's own settings suite, which `deinit` removes.
  private let settingsSuite = "ChronoTarotTests.LiveLaunch.\(UUID().uuidString)"

  /// The journal on disk the tests hand in: one no hook builds.
  private static func onDisk() -> any JournalStore {
    UnavailableJournalStore()
  }

  /// A bundle in a directory of its own, whose Info.plist gives `version`.
  private static func bundle(version: String?) throws -> Bundle {
    let directory = FileManager.default
      .temporaryDirectory
      .appending(path: "LiveLaunch-\(UUID().uuidString).bundle", directoryHint: .isDirectory)
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    var info = ["CFBundleIdentifier": "com.creekmasons.ChronoTarotTests.\(UUID().uuidString)"]
    info["CFBundleShortVersionString"] = version
    let plist = try PropertyListSerialization.data(fromPropertyList: info, format: .xml, options: 0)
    try plist.write(to: directory.appending(path: "Info.plist"))
    return try #require(Bundle(url: directory))
  }

  /// Deletes a bundle ``bundle(version:)`` made.
  private static func remove(_ bundle: Bundle) {
    do {
      try FileManager.default.removeItem(at: bundle.bundleURL)
    } catch {
      Issue.record("the test's bundle was left behind: \(error)")
    }
  }

  /// The parts the app launched with `arguments` is built from.
  private static func launch(_ arguments: [String]) -> LiveLaunch {
    LiveLaunch(arguments: arguments, journalOnDisk: onDisk)
  }

  /// A defaults domain as text, key by key, so two can be compared.
  private static func described(_ domain: [String: Any]) -> [String: String] {
    domain.mapValues { String(describing: $0) }
  }

  /// Puts `defaults`' persistent domain back as `domain` held it, if it
  /// changed, and writes nothing if it did not.
  private static func restore(_ defaults: UserDefaults, to domain: [String: Any]) {
    let now = defaults.persistentDomain(forName: CompositionRoot.appGroup) ?? [:]
    guard described(now) != described(domain) else {
      return
    }

    if domain.isEmpty {
      defaults.removePersistentDomain(forName: CompositionRoot.appGroup)
    } else {
      defaults.setPersistentDomain(domain, forName: CompositionRoot.appGroup)
    }
  }

  /// The root the app launched with `arguments` runs on, its settings in
  /// this test's own suite.
  private func root(_ arguments: [String], bundle: Bundle = .main) -> CompositionRoot {
    CompositionRoot.live(
      arguments: arguments,
      journalOnDisk: Self.onDisk,
      settingsSuite: settingsSuite,
      bundle: bundle,
    )
  }
}
#endif
