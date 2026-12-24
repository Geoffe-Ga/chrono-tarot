import SwiftData
import Synchronization

/// The one place a SwiftData container is opened, one at a time for the
/// whole process (#209).
///
/// SwiftData turns persistent history on for every store. Core Data keeps
/// the history tables' entities in one model the whole process shares, and
/// the first new store builds those entities' trigger SQL with an unguarded
/// "make it if it is missing". Two threads that each create a store before
/// that has happened once can write to the same dictionary at once, and the
/// process dies in `-[NSSQLEntity_DerivedAttributesExtension
/// _generateTriggerSQL]`. No error is thrown, so there is nothing to catch:
/// the only defence is not to overlap.
///
/// The app opens one journal at launch, so there the lock is never waited
/// for. It matters to anything that opens a second in the same process, as
/// the package's tests do all the time. It is held only for the open, which
/// is synchronous.
enum JournalContainer {
  // MARK: Internal

  /// The container for `schema` that `configuration` names, opened through
  /// `plan` if there is one.
  ///
  /// - Throws: SwiftData's error, if it cannot open the store.
  static func open(
    _ schema: Schema,
    through plan: (any SchemaMigrationPlan.Type)?,
    _ configuration: ModelConfiguration,
  ) throws -> ModelContainer {
    try opening.withLock { _ in
      try ModelContainer(for: schema, migrationPlan: plan, configurations: [configuration])
    }
  }

  // MARK: Private

  /// Held while a container is opened.
  private static let opening = Mutex(())
}
