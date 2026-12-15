import CryptoKit
import Foundation
import SwiftData
import TarotCore
import Testing
@testable import Journal

/// The migration plan and its harness (DATA-4).
///
/// Every released schema gets two tests here: one opens the store file that
/// release wrote, kept in `Fixtures/`, with the current schema; the other
/// writes a store with that schema alone, as that release did, then opens it
/// through the plan. Both read every entry back. docs/journal-migrations.md
/// is the template for `JournalSchemaV2`: its stage, its fixture and its
/// tests.
struct JournalMigrationTests {
  // MARK: Internal

  @Test
  func `the plan lists every schema oldest first, and the store writes the newest`() throws {
    let versions = JournalMigrationPlan.schemas.map(Self.version(of:))
    #expect(versions == [Schema.Version(1, 0, 0)])
    #expect(versions == versions.sorted(), "the plan lists its schemas oldest first")
    #expect(Set(versions).count == versions.count, "no two schemas share a version")
    let newest = try #require(JournalMigrationPlan.schemas.last)
    #expect(newest.versionIdentifier == JournalSchema.versionIdentifier)
    #expect(SwiftDataJournalStore.schema.version == JournalSchema.versionIdentifier)
  }

  @Test
  func `the plan has one stage between each pair of neighbouring schemas`() {
    #expect(JournalMigrationPlan.stages.count == JournalMigrationPlan.schemas.count - 1)
  }

  @Test
  func `version 1 stores the fields of docs SPEC 8_6, and nothing else`() {
    let entity = Schema(versionedSchema: JournalSchemaV1.self).entities.first
    let fields = Set(entity?.properties.map(\.name) ?? [])
    #expect(fields == [
      "id", "drawnAt", "timeZoneID", "deckID", "cardID", "orientation",
      "deckName", "cardTitle", "meaning", "kind", "note",
    ])
  }

  /// A store version 1 wrote, without the plan, opens through the plan
  /// with every entry intact.
  @Test
  func `a store written by version 1 opens through the plan with every entry intact`() async throws {
    try await Entries.inDirectory { directory in
      let entries = [Entries.entry(1), Entries.entry(2, orientation: .reversed, kind: .daily, note: "Kept.")]
      try Self.write(entries, as: JournalSchemaV1.self, in: directory)
      let store = try SwiftDataJournalStore.onDisk(in: directory)
      #expect(try await store.entries() == entries)
    }
  }

  /// The store file version 1 wrote, kept in the repository, opens with the
  /// current schema through the plan, every entry intact, and takes new
  /// entries afterwards. When `JournalSchemaV2` arrives this test stays as
  /// it is, and `JournalV2Fixture` gets one of its own
  /// (docs/journal-migrations.md).
  @Test
  func `the store file version 1 wrote opens with the current schema, every entry intact`() async throws {
    try await Entries.inDirectory { directory in
      try JournalV1Fixture.copy(to: directory)
      let store = try SwiftDataJournalStore.onDisk(in: directory)
      let read = try await store.entries()
      #expect(read == JournalV1Fixture.entries)
      #expect(read.map(\.position.rawValue) == ["major.17", "cups.14"])
      let later = Entries.entry(3, drawnAt: Date(timeIntervalSince1970: 1_900_000_000))
      try await store.append(later)
      #expect(try await store.entries() == JournalV1Fixture.entries + [later])
    }
  }

  /// The fixture is the file version 1 wrote, and it is never written
  /// again: tests open a copy, and its hash is pinned, so a regenerated or
  /// opened-in-place fixture fails here.
  @Test
  func `the version 1 fixture is the file version 1 wrote, unchanged`() throws {
    let file = try JournalV1Fixture.directory.appending(path: SwiftDataJournalStore.fileName)
    let names = try FileManager.default
      .contentsOfDirectory(atPath: JournalV1Fixture.directory.path(percentEncoded: false))
    #expect(names == [SwiftDataJournalStore.fileName], "the fixture is the store file alone, its log written in")
    let data = try Data(contentsOf: file)
    #expect(data.count == 73728)
    #expect(Array(SHA256.hash(data: data)) == Self.fixtureV1Digest)
  }

  /// A store written by a schema the plan does not list cannot be carried
  /// to the newest. It is reported as unopenable, and every file of it is
  /// left byte for byte as it was, never reset (NFR-9).
  @Test
  func `a store written by an unplanned schema opens as unopenable and is left byte for byte`() async throws {
    try await Entries.inDirectory { directory in
      try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
      try UnplannedSchema.writeStore(at: directory.appending(path: SwiftDataJournalStore.fileName))
      let before = try Entries.fingerprint(of: directory)
      #expect(before.keys.contains(SwiftDataJournalStore.fileName))
      #expect(throws: JournalError.unopenable) {
        try SwiftDataJournalStore.onDisk(in: directory)
      }
      #expect(try Entries.fingerprint(of: directory) == before)
    }
  }

  // MARK: Private

  /// The SHA-256 of the version 1 fixture as it was written, byte by byte.
  private static let fixtureV1Digest: [UInt8] = [
    150, 224, 151, 232, 244, 210, 228, 75, 200, 108, 177, 191, 163, 217, 63, 191,
    15, 32, 234, 41, 99, 38, 255, 254, 100, 162, 58, 144, 224, 117, 78, 251,
  ]

  /// The version of `schema`. A function rather than the key path
  /// `\.versionIdentifier`, which crashes the Swift 6.2 compiler when taken
  /// over an existential metatype.
  private static func version(of schema: any VersionedSchema.Type) -> Schema.Version {
    schema.versionIdentifier
  }

  /// Writes `entries` into a store in `directory` with `version` alone, as
  /// the release that shipped `version` would have, and closes it.
  ///
  /// Each later version adds a branch that builds its own rows; for version
  /// 1 they are ``JournalRecord``'s, which writes version 1's rows.
  private static func write(
    _ entries: [JournalEntry],
    as version: any VersionedSchema.Type,
    in directory: URL,
  ) throws {
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    let schema = Schema(versionedSchema: version)
    let container = try ModelContainer(
      for: schema,
      configurations: [ModelConfiguration(
        schema: schema,
        url: directory.appending(path: SwiftDataJournalStore.fileName),
        cloudKitDatabase: .none,
      )],
    )
    let context = ModelContext(container)
    for entry in entries {
      context.insert(JournalRecord.row(for: entry))
    }
    try context.save()
  }
}
