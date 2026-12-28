import DeckLibrary
import DeckStore
import Foundation
import Journal
import os
import Settings

/// The real world, read here and nowhere else (ARCH-6).
public extension CompositionRoot {
  /// The App Group the watch app, its widget extension and its intents
  /// share, named once in ``JournalLocation``. Its defaults hold the settings
  /// unless a host test hands in a suite of its own, which then checks they
  /// are left alone (#206).
  internal static let appGroup = JournalLocation.appGroup

  /// The composition root the app runs on: the operating system's secure
  /// generator (RNG-1), the deck packs in the app bundle, the journal and
  /// the settings in the App Group, a new random id for each journal entry
  /// (docs/SPEC.md 8.6), the system's time zone, the real clocks, and the
  /// wearer's calendar, which follows their settings as they change.
  ///
  /// The defaults are chosen here and nowhere else (#126): the settings
  /// store is handed the App Group's defaults (DATA-5), after the one-time
  /// copy of each setting and list from the standard defaults, where the
  /// app kept them before #37 (docs/adr/0020, docs/adr/0024). A UI test
  /// pins each setting off for its launch with `-<key> NO` arguments, and
  /// each list empty with `-<key> ()`, which the App Group's defaults read
  /// first, as the standard defaults do (QE-8, docs/adr/0022).
  static func live() -> CompositionRoot {
    live(arguments: ProcessInfo.processInfo.arguments)
  }

  /// The composition root the app runs on, as `live()` builds it, launched
  /// with `arguments`: the only place the launch arguments are read, so a
  /// host test can launch it with each Debug hook's argument and see what
  /// that changes (QE-8, re: #195). `journalOnDisk` opens the journal a
  /// launch with no journal hook uses, the App Group's; a test hands in
  /// one of its own, so a launch that lost its arguments fails the test
  /// rather than opening the App Group container of the machine running it.
  /// `settingsSuite` names the defaults the settings are kept in, the App
  /// Group's; a test hands in a suite of its own and removes it afterwards,
  /// so no host test writes the machine's App Group defaults (#206). `bundle`
  /// is the app's, whose Info.plist names the version About shows.
  internal static func live(
    arguments: [String],
    journalOnDisk: @MainActor () -> any JournalStore = appGroupJournal,
    settingsSuite: String = appGroup,
    bundle: Bundle = .main,
  ) -> CompositionRoot {
    let launch = LiveLaunch(arguments: arguments, journalOnDisk: journalOnDisk)
    let root = CompositionRoot(
      generator: SystemRandomNumberGenerator(),
      deckSource: launch.deckSource,
      entitlements: launch.entitlements,
      journal: launch.journal,
      settings: liveSettings(suite: settingsSuite),
      clock: ContinuousClock(),
      turnClock: launch.turnClock,
      makeID: { UUID() },
      timeZone: { TimeZone.current },
      now: { Date.now },
      calendar: .autoupdatingCurrent,
      dayChanges: { await DayChanges.follow(on: .default, $0) },
      reloadWidgets: WidgetReload.cardOfTheDay,
      version: version(of: bundle),
    )
    // A Debug build launched by a UI test may turn Reduce Motion on below
    // the root, and open on a page other than Draw (QE-8); Release has no
    // such hooks.
    #if DEBUG
    root.reducesMotion = launch.reducesMotion
    root.navigation.selectedArea = launch.opensOn
    #endif
    return root
  }

  private static let logger = Logger(subsystem: "com.creekmasons.ChronoTarot", category: "AppShell")

  /// The version the app in `bundle` was built as, such as 1.0.
  private static func version(of bundle: Bundle) -> String? {
    let version = bundle.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String
    if version == nil {
      logger.error("The app's Info.plist names no version")
    }
    return version
  }

  /// The journal in the App Group container, or one that cannot be opened.
  private static func appGroupJournal() -> any JournalStore {
    let container = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: appGroup)
    if container == nil {
      logger.error("The App Group container \(appGroup, privacy: .public) is not available to this build")
    }
    return journal(inContainer: container)
  }

  /// The journal in `container`'s Application Support directory, or, when
  /// there is no container or the store in it cannot be opened, a journal
  /// that says so on every use (NFR-9).
  ///
  /// The app then runs without its journal: Draw and Reference work, each
  /// draw is shown and said not to be saved, and the Journal says the
  /// journal could not be opened and has not been changed. Nothing here
  /// deletes, resets or rewrites the store, so the next launch tries the
  /// same file again. Tests open a container of their own through
  /// `live(arguments:journalOnDisk:)`.
  internal static func journal(inContainer container: URL?) -> any JournalStore {
    guard let container else {
      return UnavailableJournalStore()
    }

    do {
      return try SwiftDataJournalStore.onDisk(in: JournalLocation.directory(inContainer: container))
    } catch {
      // The store logged why; every use of the journal reports it.
      return UnavailableJournalStore()
    }
  }

  /// The settings, in the defaults of `suite`, the App Group's in the app,
  /// once the standard defaults' have been copied there, or in the standard
  /// defaults if that suite cannot be had.
  private static func liveSettings(suite: String) -> DefaultsSettingsStore {
    guard let shared = UserDefaults(suiteName: suite) else {
      logger.error("The App Group defaults \(suite, privacy: .public) are not available; using the app's own")
      return DefaultsSettingsStore(defaults: .standard)
    }

    if let appDomain = Bundle.main.bundleIdentifier {
      let copied = SettingsMigration.copyOnce(from: .standard, domain: appDomain, to: shared, domain: suite)
      logger.info("Copied \(copied.count) settings into the App Group's defaults")
    }
    return DefaultsSettingsStore(defaults: shared)
  }
}

// MARK: - LiveLaunch

/// What the launch arguments may change in the app `live(arguments:)`
/// builds: the deck source, the decks the wearer owns, the journal, the
/// clock the card's turn waits on, and, in Debug, Reduce Motion and the page
/// it opens on. A Debug build launched by a UI test
/// reads each from its hook (QE-8); Release has no hooks and builds the
/// same parts whatever it is launched with.
@MainActor
struct LiveLaunch {
  // MARK: Lifecycle

  /// The parts the app launched with `arguments` is built from, its
  /// journal opened by `journalOnDisk` unless a hook keeps it in memory.
  init(arguments: [String], journalOnDisk: @MainActor () -> any JournalStore) {
    #if DEBUG
    self.deckSource = DebugLaunchHooks.deckSource(Self.bundledDecks(), arguments: arguments)
    self.entitlements = DebugLaunchHooks.entitlements(arguments: arguments)
    self.journal = DebugLaunchHooks.journal(arguments: arguments) ?? journalOnDisk()
    self.turnClock = DebugLaunchHooks.turnClock(ContinuousClock(), arguments: arguments)
    self.reducesMotion = DebugLaunchHooks.reducesMotion(arguments: arguments)
    self.opensOn = DebugLaunchHooks.opensOn(arguments: arguments)
    #else
    self.deckSource = Self.bundledDecks()
    self.entitlements = StoreKitEntitlementProvider(storefront: StoreKitStorefront())
    self.journal = journalOnDisk()
    self.turnClock = ContinuousClock()
    #endif
  }

  // MARK: Internal

  /// The deck packs in the app bundle, which a Debug build may wrap so the
  /// first read fails.
  let deckSource: any DeckSource

  /// Which decks the wearer has bought: what the App Store says, in every
  /// Release build (docs/adr/0037). A Debug build's are a fake's, which owns
  /// nothing unless a hook says so, unless a hook asks for the App Store.
  let entitlements: any EntitlementProvider

  /// The journal on disk, which a Debug build may hold in memory instead,
  /// empty or holding the reversed-entry fixtures.
  let journal: any JournalStore

  /// The clock the card's turn waits on, which a Debug build may hold
  /// until the turn is skipped.
  let turnClock: any Clock<Duration>

  #if DEBUG
  /// Whether the root turns Reduce Motion on for every view below it.
  let reducesMotion: Bool

  /// The page the app opens on.
  let opensOn: Area
  #endif

  // MARK: Private

  /// The directories in the app bundle that hold deck packs, in the order the
  /// library reads them: the real packs first, so the first free one is the
  /// default deck, then the development packs, which only Debug builds bundle
  /// (docs/adr/0016, docs/adr/0030).
  private static let deckDirectories = ["Decks", "DevelopmentDecks"]

  /// The deck packs in the app bundle's deck directories; a directory the
  /// bundle lacks is left out.
  private static func bundledDecks() -> BundleDeckSource {
    let roots = deckDirectories.compactMap { Bundle.main.url(forResource: $0, withExtension: nil) }
    return BundleDeckSource(roots: roots)
  }
}
