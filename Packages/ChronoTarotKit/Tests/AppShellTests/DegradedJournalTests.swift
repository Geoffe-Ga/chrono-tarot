import CryptoKit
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

/// The app over a journal it cannot open (NFR-9, FR-JRN-9): the Journal
/// says the journal couldn't be opened and hasn't been changed, Draw draws
/// and shows each card unsaved, Reference works, and the store's file is
/// byte for byte as it was. Each test opens a container of its own through
/// the journal opener `live()` uses, so the real path from the App Group to
/// the store is the one tested.
@MainActor
struct DegradedJournalTests {
  // MARK: Internal

  /// The app as `live(arguments:)` builds it, its journal opened by the
  /// real opener over a container holding a file that is not a journal.
  @Test
  func `a launch over a store that cannot be opened says so in the Journal, and leaves the file as it was`(
  ) async throws {
    // A settings suite of the test's own, so the launch never writes the
    // App Group's defaults of the machine running it (#206).
    let suite = "ChronoTarotTests.DegradedJournal.\(UUID().uuidString)"
    defer { UserDefaults(suiteName: suite)?.removePersistentDomain(forName: suite) }
    try await Self.inCorruptContainer { container, before in
      let root = CompositionRoot.live(
        arguments: [Self.app],
        journalOnDisk: { CompositionRoot.journal(inContainer: container) },
        settingsSuite: suite,
      )
      root.navigation.selectedArea = .journal
      await root.reloadJournal()
      #expect(root.journal.loadFailed)
      #expect(root.journal.isUnopenable, "the Journal says the journal couldn't be opened and hasn't been changed")
      #expect(root.journal.entries.isEmpty)
      let after = try Self.hash(in: container)
      #expect(after == before)
    }
  }

  /// Draw and Reference work over the same opener, with the fixture decks
  /// in place of the bundle's: a draw is shown, said not to be saved, and
  /// offers no note; Reference loads its deck.
  @Test
  func `over a store that cannot be opened, Draw shows each card unsaved and Reference works`() async throws {
    try await Self.inCorruptContainer { container, before in
      let root = try Self.root(journal: CompositionRoot.journal(inContainer: container))
      await root.draw.draw()
      #expect(root.draw.revealed != nil, "the card is drawn and shown")
      #expect(root.draw.saveStatus == .notSaved)
      #expect(root.draw.unsavedDraws == 1)
      #expect(!root.draw.canEditNote, "an unsaved card has no entry to note")
      root.navigation.selectedArea = .reference
      await root.pageChanged()
      #expect(root.reference.status == .ready)
      root.navigation.selectedArea = .journal
      await root.reloadJournal()
      #expect(root.journal.isUnopenable)
      #expect(try Self.hash(in: container) == before, "nothing the app did changed the file")
    }
  }

  @Test
  func `a launch with no App Group container runs without its journal and says it couldn't be opened`() async {
    let journal = CompositionRoot.journal(inContainer: nil)
    #expect(journal is UnavailableJournalStore)
    await #expect(throws: JournalError.unopenable) {
      try await journal.append(JournalEntry.fixture())
    }
  }

  /// The opener opens a store that can be opened: the degraded journal is
  /// only for one that cannot.
  @Test
  func `a container whose store opens gives the journal on disk, which saves`() async throws {
    try await Self.inContainer { container in
      let journal = CompositionRoot.journal(inContainer: container)
      #expect(journal is SwiftDataJournalStore)
      try await journal.append(JournalEntry.fixture())
      #expect(try await journal.entries() == [JournalEntry.fixture()])
      #expect(FileManager.default.fileExists(atPath: Self.storeFile(in: container).path(percentEncoded: false)))
    }
  }

  /// No code in the journal or the shell deletes, resets or replaces the
  /// store, stops the app over it, or throws a write's error away (NFR-9,
  /// docs/SPEC.md 2.3). Behaviour cannot show that nothing *anywhere*
  /// would, so the sources are read for the calls that could.
  @Test
  func `nothing in the journal or the shell deletes, resets or replaces the store`() throws {
    // The last two are spelled in halves, so the lint rules that forbid
    // them in code do not read these strings as the calls themselves.
    let forbidden = [
      "removeItem(", "destroyPersistentStore", "replacePersistentStore", "deleteAllData",
      "trashItem(", "fatal" + "Error(", "try" + "?",
    ]
    let directories = ["Packages/ChronoTarotKit/Sources/Journal", "Packages/ChronoTarotKit/Sources/AppShell"]
    var read = 0
    for directory in directories {
      for path in Self.swiftFiles(under: directory) {
        let lines = try Repository.sourceLines(path)
        read += 1
        for (number, line) in lines.enumerated() where !line.hasPrefix("//") {
          // An optional entry's type ends in the letters of the last call.
          let code = line.replacing("JournalEntry?", with: "JournalEntry")
          for call in forbidden {
            #expect(!code.contains(call), "\(path):\(number + 1) calls \(call)")
          }
        }
      }
    }
    #expect(read >= 10, "the sources were found and read")
  }

  // MARK: Private

  /// The program's own name, which the arguments always start with.
  private static let app = "ChronoTarot"

  /// The store's file in `container`, where the opener looks for it.
  private static func storeFile(in container: URL) -> URL {
    container.appending(path: "Library/Application Support", directoryHint: .isDirectory)
      .appending(path: SwiftDataJournalStore.fileName)
  }

  /// The size and SHA-256 of the store's file in `container`.
  private static func hash(in container: URL) throws -> String {
    let data = try Data(contentsOf: storeFile(in: container))
    return "\(data.count) " + SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
  }

  /// A new container of the test's own, removed afterwards.
  private static func inContainer(_ body: (URL) async throws -> Void) async throws {
    let manager = FileManager.default
    let container = manager.temporaryDirectory
      .appending(path: "ChronoTarotKit.AppShellTests.\(UUID().uuidString)", directoryHint: .isDirectory)
    defer {
      #expect(throws: Never.self, "the test's container should be removed") {
        try manager.removeItem(at: container)
      }
    }
    try manager.createDirectory(at: container, withIntermediateDirectories: true)
    try await body(container)
  }

  /// A container whose store's file holds bytes that are not a journal,
  /// handed to `body` with the file's hash before anything opened it.
  private static func inCorruptContainer(_ body: (URL, String) async throws -> Void) async throws {
    try await inContainer { container in
      let file = storeFile(in: container)
      try FileManager.default.createDirectory(
        at: file.deletingLastPathComponent(),
        withIntermediateDirectories: true,
      )
      try Data("This is not a journal, and it is the wearer's file.".utf8).write(to: file)
      try await body(container, hash(in: container))
    }
  }

  /// A root over the fixture decks and `journal`.
  private static func root(journal: any JournalStore) throws -> CompositionRoot {
    try CompositionRoot(
      generator: SeededGenerator(seed: 7),
      deckSource: FixtureDeckSource.fixtures("fixture-deck"),
      entitlements: FreeDeckEntitlementProvider(),
      journal: journal,
      settings: InMemorySettingsStore(),
      clock: ImmediateClock(),
      turnClock: ImmediateClock(),
      makeID: SequentialIDs().next,
      timeZone: { .gmt },
      now: { Date(timeIntervalSince1970: 1_800_000_000) },
      calendar: Calendar(identifier: .gregorian),
    )
  }

  /// The Swift files under `directory`, as paths from the repository's top.
  private static func swiftFiles(under directory: String) -> [String] {
    let root = Repository.root.appending(path: directory, directoryHint: .isDirectory)
    let enumerator = FileManager.default.enumerator(atPath: root.path(percentEncoded: false))
    var found: [String] = []
    while let relative = enumerator?.nextObject() as? String {
      if relative.hasSuffix(".swift") {
        found.append("\(directory)/\(relative)")
      }
    }
    return found.sorted()
  }
}
