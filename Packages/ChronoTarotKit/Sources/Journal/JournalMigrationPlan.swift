import SwiftData

// MARK: - JournalMigrationPlan

/// Every version of the journal's schema, oldest first, and the stages
/// between them (DATA-4).
///
/// Version 1 is the first, so there is nothing to migrate yet. The store
/// always opens through this plan, so a store written by any listed version
/// is carried to the newest, and a store SwiftData cannot carry is reported,
/// never reset (NFR-9).
enum JournalMigrationPlan: SchemaMigrationPlan {
  /// The schemas, oldest first. The last is the one the store writes.
  static var schemas: [any VersionedSchema.Type] {
    [JournalSchemaV1.self]
  }

  /// One stage per step between neighbouring schemas: none yet.
  static var stages: [MigrationStage] {
    []
  }
}

/// The schema the store reads and writes: the newest in the plan.
typealias JournalSchema = JournalSchemaV1
