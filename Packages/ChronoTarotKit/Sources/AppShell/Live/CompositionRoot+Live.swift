import DeckLibrary
import Foundation
import Journal
import os
import Settings

/// The real world, read here and nowhere else (ARCH-6).
public extension CompositionRoot {
  /// The directories in the app bundle that hold deck packs, in the order the
  /// library reads them: the real packs first, so the first free one is the
  /// default deck, then the development pack, which only Debug builds bundle
  /// (docs/adr/0016). A directory the bundle lacks is left out.
  private static let deckDirectories = ["Decks", "DevelopmentDecks"]

  /// The App Group the watch app, and later its widget extension and
  /// intents, share (docs/SPEC.md 5, owner ruling on #37, 2026-12-12). It
  /// must match the watch app's entitlement, which App/project.yml sets as
  /// `group.$(CHRONOTAROT_BUNDLE_ID)` (docs/adr/0024);
  /// scripts/xcodeproj/check.py fails the gate when they differ.
  private static let appGroup = "group.com.creekmasons.ChronoTarot"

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
    let root = CompositionRoot(
      generator: SystemRandomNumberGenerator(),
      deckSource: liveDeckSource(),
      journal: liveJournal(),
      settings: liveSettings(),
      clock: ContinuousClock(),
      turnClock: turnClock(),
      makeID: { UUID() },
      timeZone: { TimeZone.current },
      now: { Date.now },
      calendar: .autoupdatingCurrent,
    )
    // A Debug build launched by a UI test may turn Reduce Motion on below
    // the root (QE-8); Release has no such hook.
    #if DEBUG
    root.reducesMotion = DebugLaunchHooks.reducesMotion(arguments: ProcessInfo.processInfo.arguments)
    #endif
    return root
  }

  private static let logger = Logger(subsystem: "com.creekmasons.ChronoTarot", category: "AppShell")

  /// The deck packs in the app bundle. A Debug build launched by a UI test
  /// may wrap them so the first read fails (QE-8); Release has no such hook.
  private static func liveDeckSource() -> any DeckSource {
    let roots = deckDirectories.compactMap { Bundle.main.url(forResource: $0, withExtension: nil) }
    let bundled = BundleDeckSource(roots: roots)
    #if DEBUG
    return DebugLaunchHooks.deckSource(bundled, arguments: ProcessInfo.processInfo.arguments)
    #else
    return bundled
    #endif
  }

  /// The journal: SwiftData in the App Group container's Application
  /// Support directory, so the widget and intents can read it
  /// (docs/SPEC.md 5). A Debug build launched by a UI test may hold it in
  /// memory instead (QE-8); Release has no such hook.
  ///
  /// If the container or the store cannot be opened, the app runs on a
  /// journal that reports every read and write as unavailable, and the file
  /// is left as it is (NFR-9).
  private static func liveJournal() -> any JournalStore {
    #if DEBUG
    if let inMemory = DebugLaunchHooks.journal(arguments: ProcessInfo.processInfo.arguments) {
      return inMemory
    }
    #endif
    return appGroupJournal()
  }

  /// The journal in the App Group container, or one that is unavailable.
  private static func appGroupJournal() -> any JournalStore {
    guard let container = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: appGroup) else {
      logger.error("The App Group container \(appGroup, privacy: .public) is not available to this build")
      return UnavailableJournalStore()
    }

    let directory = container.appending(path: "Library/Application Support", directoryHint: .isDirectory)
    do {
      return try SwiftDataJournalStore.onDisk(in: directory)
    } catch {
      // The store logged why; the error is the one every use will report.
      return UnavailableJournalStore()
    }
  }

  /// The settings, in the App Group's defaults once the standard defaults'
  /// have been copied there, or in the standard defaults if the App Group's
  /// cannot be had.
  private static func liveSettings() -> DefaultsSettingsStore {
    guard let shared = UserDefaults(suiteName: appGroup) else {
      logger.error("The App Group defaults \(appGroup, privacy: .public) are not available; using the app's own")
      return DefaultsSettingsStore(defaults: .standard)
    }

    if let appDomain = Bundle.main.bundleIdentifier {
      let copied = SettingsMigration.copyOnce(from: .standard, domain: appDomain, to: shared, domain: appGroup)
      logger.info("Copied \(copied.count) settings into the App Group's defaults")
    }
    return DefaultsSettingsStore(defaults: shared)
  }

  /// The clock the card's turn waits on. A Debug build launched by a UI
  /// test may hold the turn until it is skipped (QE-8); Release has no such
  /// hook.
  private static func turnClock() -> any Clock<Duration> {
    #if DEBUG
    DebugLaunchHooks.turnClock(ContinuousClock(), arguments: ProcessInfo.processInfo.arguments)
    #else
    ContinuousClock()
    #endif
  }
}
