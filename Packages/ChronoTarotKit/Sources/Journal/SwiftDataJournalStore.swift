public import Foundation
import os
public import SwiftData

/// The journal the app keeps: SwiftData, versioned from the first release
/// (docs/SPEC.md 8.6, DATA-4).
///
/// It is a model actor, so its model context is used only on the actor's own
/// executor and never crosses an isolation boundary (ARCH-7). Features never
/// see it or any SwiftData type; they save and list through ``JournalStore``
/// (ARCH-2).
///
/// It never deletes or resets a store it cannot open or read (NFR-9). A
/// store that cannot be opened is reported as ``JournalError/unavailable``
/// and its file is left as it is.
@ModelActor
public actor SwiftDataJournalStore: JournalStore {
  // MARK: Lifecycle

  /// A store over `configuration`, opened through the migration plan, so a
  /// store written by an older schema is carried to the newest (DATA-4).
  ///
  /// - Throws: ``JournalError/unavailable`` if SwiftData cannot open it.
  init(opening configuration: ModelConfiguration) throws(JournalError) {
    let container = try Self.reporting("The journal could not be opened") {
      try ModelContainer(for: Self.schema, migrationPlan: JournalMigrationPlan.self, configurations: [configuration])
    }
    self.init(modelContainer: container)
  }

  // MARK: Public

  /// The name of the store's file in the directory it is opened in.
  public static let fileName = "Journal.store"

  /// A store held in memory, gone when it is released. Tests use it (QE-7),
  /// and so do UI tests, through a Debug-only launch argument (QE-8). Each
  /// one is empty and shares nothing with any other.
  ///
  /// - Throws: ``JournalError/unavailable`` if SwiftData cannot make it.
  public static func inMemory() throws(JournalError) -> SwiftDataJournalStore {
    try SwiftDataJournalStore(opening: ModelConfiguration(
      schema: schema,
      isStoredInMemoryOnly: true,
      groupContainer: .none,
      cloudKitDatabase: .none,
    ))
  }

  /// The store in the file ``fileName`` in `directory`, which is made if it
  /// is missing, as is the file. The app passes its App Group container's
  /// Application Support directory, so the widget and intents can read the
  /// same store (docs/SPEC.md 5).
  ///
  /// - Throws: ``JournalError/unavailable`` if the directory cannot be made
  ///   or the store cannot be opened. The file is left as it is.
  public static func onDisk(in directory: URL) throws(JournalError) -> SwiftDataJournalStore {
    do {
      try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    } catch {
      logger.error("The journal's directory could not be made: \(error)")
      throw .unavailable
    }
    return try SwiftDataJournalStore(opening: ModelConfiguration(
      schema: schema,
      url: directory.appending(path: fileName, directoryHint: .notDirectory),
      cloudKitDatabase: .none,
    ))
  }

  public func append(_ entry: JournalEntry) throws(JournalError) {
    // Each write has a context of its own, used here and dropped on return,
    // so a save that fails leaves nothing pending: no later read shows the
    // entry as saved, and no later save writes it by surprise. Neither
    // `rollback()` nor `delete(_:)` takes an insert back from a context's
    // reads.
    //
    // The id is checked first because `@Attribute(.unique)` makes an insert
    // with a held id an upsert, which would write over the entry already
    // saved (``JournalStore/append(_:)``).
    let id = entry.id
    let held = try Self.reporting("The journal could not be read") {
      try modelContext.fetchCount(FetchDescriptor<JournalSchema.Entry>(predicate: #Predicate { $0.id == id }))
    }
    guard held == 0 else {
      throw .duplicate
    }

    let write = ModelContext(modelContainer)
    write.insert(JournalRecord.row(for: entry))
    try Self.reporting("A journal entry could not be saved") {
      try write.save()
    }
  }

  public func entries() throws(JournalError) -> [JournalEntry] {
    try read(FetchDescriptor<JournalSchema.Entry>(sortBy: [SortDescriptor(\.drawnAt), SortDescriptor(\.id)]))
  }

  public func page(newestFirstFrom offset: Int, limit: Int) throws(JournalError) -> [JournalEntry] {
    guard limit > 0 else {
      return []
    }

    return try read(Self.pageDescriptor(offset: Swift.max(offset, 0), limit: limit))
  }

  public func setNote(_ note: String?, forEntry id: UUID) throws(JournalError) -> JournalEntry {
    // A context of its own, as `append` has, so a save that fails leaves no
    // changed note pending for a later read or save to pick up.
    let write = ModelContext(modelContainer)
    let rows = try Self.reporting("The journal could not be read") {
      try write.fetch(Self.descriptor(for: [id]))
    }
    guard let row = rows.first else {
      throw .missing
    }

    let entry = try JournalRecord.entry(from: row).withNote(note)
    row.note = entry.note
    try Self.reporting("A journal note could not be saved") {
      try write.save()
    }
    return entry
  }

  public func delete(_ ids: Set<UUID>) throws(JournalError) {
    guard !ids.isEmpty else {
      return
    }

    try deleteRows(Self.descriptor(for: ids))
  }

  public func deleteAll() throws(JournalError) {
    // Fetched and deleted row by row in one context and one save, rather
    // than SwiftData's batch delete, so it behaves alike in memory and on
    // disk and a failed save deletes nothing.
    try deleteRows(FetchDescriptor<JournalSchema.Entry>())
  }

  public func count() throws(JournalError) -> Int {
    try Self.reporting("The journal could not be read") {
      try modelContext.fetchCount(FetchDescriptor<JournalSchema.Entry>())
    }
  }

  public func holding(_ ids: Set<UUID>) throws(JournalError) -> [JournalEntry] {
    guard !ids.isEmpty else {
      return []
    }

    var descriptor = Self.descriptor(for: ids)
    descriptor.sortBy = [SortDescriptor(\.drawnAt), SortDescriptor(\.id)]
    return try read(descriptor)
  }

  // MARK: Internal

  /// The schema the store opens with: the newest in the migration plan.
  static var schema: Schema {
    Schema(versionedSchema: JournalSchema.self)
  }

  /// How many rows the store has mapped into entries since it was opened.
  /// Tests read it to prove a page maps only its own rows (FR-JRN-2).
  private(set) var rowsMapped = 0

  /// The fetch for one page: the reverse of ``entries()``'s order, with
  /// SQLite skipping `offset` rows and stopping after `limit`, so only the
  /// page's rows are fetched and mapped (FR-JRN-2).
  static func pageDescriptor(offset: Int, limit: Int) -> FetchDescriptor<JournalSchema.Entry> {
    var descriptor = FetchDescriptor<JournalSchema.Entry>(sortBy: [
      SortDescriptor(\.drawnAt, order: .reverse),
      SortDescriptor(\.id, order: .reverse),
    ])
    descriptor.fetchOffset = offset
    descriptor.fetchLimit = limit
    return descriptor
  }

  /// The fetch for the rows whose ids are in `ids`, and no others.
  static func descriptor(for ids: Set<UUID>) -> FetchDescriptor<JournalSchema.Entry> {
    let wanted = Array(ids)
    return FetchDescriptor<JournalSchema.Entry>(predicate: #Predicate { wanted.contains($0.id) })
  }

  // MARK: Private

  private static let logger = Logger(subsystem: "com.creekmasons.ChronoTarot", category: "Journal")

  /// What `work` returns. If it throws, the error is logged after `failure`
  /// and reported as ``JournalError/unavailable`` (ARCH-9, ARCH-10). The
  /// error is logged private: a failed save can describe the entry, note
  /// and all.
  private static func reporting<Value>(
    _ failure: String,
    _ work: () throws -> Value,
  ) throws(JournalError) -> Value {
    do {
      return try work()
    } catch {
      logger.error("\(failure, privacy: .public): \(error)")
      throw .unavailable
    }
  }

  /// Deletes the rows `descriptor` fetches, in a context of its own and one
  /// save, so the delete is all or none and a failed save leaves nothing
  /// pending.
  private func deleteRows(_ descriptor: FetchDescriptor<JournalSchema.Entry>) throws(JournalError) {
    let write = ModelContext(modelContainer)
    let rows = try Self.reporting("The journal could not be read") {
      try write.fetch(descriptor)
    }
    for row in rows {
      write.delete(row)
    }
    try Self.reporting("Journal entries could not be deleted") {
      try write.save()
    }
  }

  /// The entries `descriptor` fetches, in its order.
  ///
  /// - Throws: ``JournalError/unavailable`` if the store cannot be read, or
  ///   ``JournalError/unreadable`` if a row names what this version does not
  ///   know.
  private func read(_ descriptor: FetchDescriptor<JournalSchema.Entry>) throws(JournalError) -> [JournalEntry] {
    let rows = try Self.reporting("The journal could not be read") {
      try modelContext.fetch(descriptor)
    }
    var entries: [JournalEntry] = []
    entries.reserveCapacity(rows.count)
    for row in rows {
      try entries.append(JournalRecord.entry(from: row))
    }
    rowsMapped += rows.count
    return entries
  }
}
