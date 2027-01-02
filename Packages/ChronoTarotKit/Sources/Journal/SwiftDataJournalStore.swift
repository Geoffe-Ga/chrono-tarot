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
/// store that cannot be opened is reported as ``JournalError/unopenable``
/// and its file is left as it is, byte for byte.
///
/// A store on disk is protected by the system's data protection (NFR-8):
/// its directory and every file of it are encrypted while the watch is
/// locked after a restart, until the wearer first unlocks it
/// (docs/adr/0027).
@ModelActor
public actor SwiftDataJournalStore: JournalStore {
  // MARK: Lifecycle

  /// A store over `configuration`, opened through the migration plan, so a
  /// store written by an older schema is carried to the newest (DATA-4).
  ///
  /// - Throws: ``JournalError/unopenable`` if SwiftData cannot open it.
  init(opening configuration: ModelConfiguration) throws(JournalError) {
    let container: ModelContainer
    do {
      container = try JournalContainer.open(Self.schema, through: JournalMigrationPlan.self, configuration)
    } catch {
      Self.logger.error("The journal could not be opened: \(error)")
      throw .unopenable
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
  /// - Throws: ``JournalError/unopenable`` if SwiftData cannot make it.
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
  /// The directory is given ``fileProtection`` before the store is opened,
  /// so every file SQLite makes in it starts protected, and each file of the
  /// store is given it again once the store has opened (NFR-8). A store
  /// that cannot be opened is never touched: not its bytes, and not its
  /// protection.
  ///
  /// - Throws: ``JournalError/unopenable`` if the directory cannot be made
  ///   or protected, the store cannot be opened, or its files cannot be
  ///   protected. The file is left as it is.
  public static func onDisk(in directory: URL) throws(JournalError) -> SwiftDataJournalStore {
    try onDisk(in: directory, protect: giveProtection)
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

  public func ids() throws(JournalError) -> Set<UUID> {
    // Asking for the id alone, with `propertiesToFetch`, was slower: 0.20 s
    // for 5,000 rows on a Mac, where whole rows took 0.16 s (re: #279).
    try Self.reporting("The journal could not be read") {
      try Set(modelContext.fetch(FetchDescriptor<JournalSchema.Entry>()).map(\.id))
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

  public func dailyCards(drawnIn dates: Range<Date>) throws(JournalError) -> [JournalEntry] {
    try read(Self.dailyDescriptor(drawnIn: dates))
  }

  // MARK: Internal

  /// The data protection a store on disk is given (NFR-8): encrypted from
  /// a restart until the wearer first unlocks the watch, and readable from
  /// then on, so the widget and intents that share the App Group can read
  /// the journal while the watch is locked on the wrist (docs/SPEC.md 5,
  /// docs/adr/0027).
  static let fileProtection = FileProtectionType.completeUntilFirstUserAuthentication

  /// The schema the store opens with: the newest in the migration plan.
  static var schema: Schema {
    Schema(versionedSchema: JournalSchema.self)
  }

  /// How many rows the store has mapped into entries since it was opened.
  /// Tests read it to prove a page maps only its own rows (FR-JRN-2).
  private(set) var rowsMapped = 0

  /// ``onDisk(in:)``, with `protect` giving a file or directory a data
  /// protection class. The app's `protect` is the file system's; tests pass
  /// one that records what it is asked, or throws, because no simulator and
  /// not every Mac records the class a file is given (docs/adr/0027).
  static func onDisk(
    in directory: URL,
    protect: (URL, FileProtectionType) throws -> Void,
  ) throws(JournalError) -> SwiftDataJournalStore {
    do {
      try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
      try protect(directory, fileProtection)
    } catch {
      logger.error("The journal's directory could not be made or protected: \(error)")
      throw .unopenable
    }
    let store = try SwiftDataJournalStore(opening: ModelConfiguration(
      schema: schema,
      url: directory.appending(path: fileName, directoryHint: .notDirectory),
      cloudKitDatabase: .none,
    ))
    do {
      for file in storeFiles(in: directory)
        where FileManager.default.fileExists(atPath: file.path(percentEncoded: false))
      {
        try protect(file, fileProtection)
      }
    } catch {
      logger.error("The journal's files could not be protected: \(error)")
      throw .unopenable
    }
    return store
  }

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

  /// The fetch for the cards of the day drawn in `dates`, oldest first, and
  /// no others. ``JournalReader`` reads with it too.
  static func dailyDescriptor(drawnIn dates: Range<Date>) -> FetchDescriptor<JournalSchema.Entry> {
    let daily = JournalRecord.name(of: .daily)
    let start = dates.lowerBound
    let end = dates.upperBound
    return FetchDescriptor<JournalSchema.Entry>(
      predicate: #Predicate { $0.kind == daily && $0.drawnAt >= start && $0.drawnAt < end },
      sortBy: [SortDescriptor(\.drawnAt), SortDescriptor(\.id)],
    )
  }

  /// The entries `descriptor` fetches in `context`, in its order.
  ///
  /// - Throws: ``JournalError/unavailable`` if the store cannot be read, or
  ///   ``JournalError/unreadable`` if a row names what this version does not
  ///   know.
  static func entries(
    _ descriptor: FetchDescriptor<JournalSchema.Entry>,
    in context: ModelContext,
  ) throws(JournalError) -> [JournalEntry] {
    let rows = try reporting("The journal could not be read") {
      try context.fetch(descriptor)
    }
    var entries: [JournalEntry] = []
    entries.reserveCapacity(rows.count)
    for row in rows {
      try entries.append(JournalRecord.entry(from: row))
    }
    return entries
  }

  /// The fetch for the rows whose ids are in `ids`, and no others.
  static func descriptor(for ids: Set<UUID>) -> FetchDescriptor<JournalSchema.Entry> {
    let wanted = Array(ids)
    return FetchDescriptor<JournalSchema.Entry>(predicate: #Predicate { wanted.contains($0.id) })
  }

  /// The files a store in `directory` is kept in: the store itself, and
  /// SQLite's write-ahead log and its index, which hold entries too until
  /// they are written into the store.
  static func storeFiles(in directory: URL) -> [URL] {
    ["", "-wal", "-shm"].map { suffix in
      directory.appending(path: fileName + suffix, directoryHint: .notDirectory)
    }
  }

  // MARK: Private

  private static let logger = Logger(subsystem: "com.creekmasons.ChronoTarot", category: "Journal")

  /// Gives the file or directory at `url` the data protection class
  /// `protection`, through the file system (NFR-8).
  private static func giveProtection(to url: URL, _ protection: FileProtectionType) throws {
    try FileManager.default.setAttributes(
      [.protectionKey: protection],
      ofItemAtPath: url.path(percentEncoded: false),
    )
  }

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

  /// The entries `descriptor` fetches from this store, counted in
  /// ``rowsMapped``.
  private func read(_ descriptor: FetchDescriptor<JournalSchema.Entry>) throws(JournalError) -> [JournalEntry] {
    let entries = try Self.entries(descriptor, in: modelContext)
    rowsMapped += entries.count
    return entries
  }
}
