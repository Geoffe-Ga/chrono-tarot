# Journal migrations

The journal is a SwiftData store opened through `JournalMigrationPlan` (DATA-4, docs/adr/0024). Every change to its schema ships with a migration and with tests that open a store the previous version wrote. This is the template for the first change, `JournalSchemaV2`. Follow it for every later version too.

The rule behind it is NFR-9: the app never deletes or resets the journal. A migration that cannot run leaves the store as it was and reports it unopenable (docs/adr/0027). The tests prove that a wearer's journal comes through the upgrade intact.

## What version 1 left behind

- `Packages/ChronoTarotKit/Sources/Journal/JournalSchemaV1.swift` is the schema version 1 wrote. Never edit it after it has shipped.
- `Packages/ChronoTarotKit/Tests/JournalTests/Fixtures/JournalV1/Journal.store` is a store file version 1 wrote, with its log written in. `JournalV1Fixture` lists its entries field by field.
- `JournalMigrationTests` has two tests for version 1. One opens a copy of the fixture with the current schema. The other writes a store with `JournalSchemaV1` alone and opens it through the plan.
- The fixture's SHA-256 is pinned in `the version 1 fixture is the file version 1 wrote, unchanged`. Tests open a copy and never the fixture itself. If that test fails, someone has regenerated or written to the fixture. Restore it from git; do not update the hash.

## Adding version 2

1. **Write the failing tests first.**
   - In `JournalMigrationTests`, update `the plan lists every schema oldest first` to expect `[1.0.0, 2.0.0]`.
   - Add a test in the shape below. It opens the version 1 fixture through the plan and checks every field V2 adds, as the stage fills them in.
   - Leave the existing version 1 tests unchanged. They now prove that a V1 store reaches V2.
2. **Add the schema.** Add `JournalSchemaV2.swift` beside `JournalSchemaV1.swift`, with `versionIdentifier` `Schema.Version(2, 0, 0)` and its own `@Model` types. Do not change `JournalSchemaV1`.
3. **Add the stage.** In `JournalMigrationPlan`, append `JournalSchemaV2.self` to `schemas` and a stage from V1 to V2 to `stages`. Use `.lightweight` when SwiftData can infer the change, such as a new optional field. Use `.custom` with a `didMigrate` when values must be computed. Then point `typealias JournalSchema` at `JournalSchemaV2`.
4. **Map the new fields.** Update `JournalRecord` for the new fields, and `JournalEntry` if the app shows them.
5. **Make the version 2 fixture** once V2 is the version that ships, so V3 can be tested from it:
   - Write a temporary test that saves known entries with `JournalSchemaV2` alone to a directory outside the repository, run it, and delete the test.
   - Check that the `-wal` file it leaves is empty, then copy only `Journal.store` to `Tests/JournalTests/Fixtures/JournalV2/`.
   - Add `JournalV2Fixture` with its entries spelled out field by field, and a test that pins the fixture's hash.
   - Check the file holds no path from the machine that wrote it, for example by running `strings Journal.store` and reading the output.
6. **Run the gate.** Run `scripts/check-all.sh`. The package tests run on the Mac and on the watchOS simulators, so the fixture opens under each SwiftData the app supports.

## The test template

```swift
/// The store file version 1 wrote opens with schema version 2 through the
/// plan: every version 1 field intact, and each field V2 adds as the stage
/// fills it in.
@Test
func `the store file version 1 wrote migrates to version 2, every entry intact`() async throws {
  try await Entries.inDirectory { directory in
    try JournalV1Fixture.copy(to: directory)
    let store = try SwiftDataJournalStore.onDisk(in: directory)
    let read = try await store.entries()
    // What version 1 stored is unchanged.
    #expect(read.map(\.id) == JournalV1Fixture.entries.map(\.id))
    #expect(read.map(\.note) == JournalV1Fixture.entries.map(\.note))
    // Each field V2 adds holds the value the stage gives a V1 row, for
    // example:
    // #expect(read.map(\.newField) == [expectedForFirst, expectedForSecond])
    // And the migrated store takes new entries.
    try await store.append(Entries.entry(3, drawnAt: Date(timeIntervalSince1970: 1_900_000_000)))
    #expect(try await store.entries().count == JournalV1Fixture.entries.count + 1)
  }
}
```

A migration that must refuse a store, because it cannot carry it, needs a test too. Write a store the stage cannot carry, as `a store written by an unplanned schema opens as unopenable and is left byte for byte` does. Then check that `onDisk(in:)` throws `JournalError.unopenable` and that `Entries.fingerprint(of:)` is unchanged.
