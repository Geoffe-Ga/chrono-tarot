public import Foundation
import os
import SwiftData

/// The journal on disk, for a process that only looks: the widget extension
/// (FR-SYS-4, docs/adr/0033).
///
/// It has no way to write. It opens the store read-only and without the
/// migration plan, so it never makes, migrates or repairs one: that is the
/// app's to do, once, at its next launch (DATA-4, NFR-9). A store whose
/// schema is not this version's is therefore ``JournalError/unopenable``
/// here, and its file is left as it is.
///
/// Each read opens the store and lets it go again, so what it answers is what
/// the app last saved, and a suspended extension holds nothing open.
public struct JournalReader: Sendable {
  // MARK: Lifecycle

  /// A reader of the store in `directory`, or, when the directory is not
  /// known because the App Group container is not available, one whose every
  /// read fails.
  public init(directory: URL?) {
    self.directory = directory
  }

  // MARK: Public

  /// The cards of the day drawn in `dates`, oldest first, as
  /// ``JournalStore/dailyCards(drawnIn:)`` answers them.
  ///
  /// A journal that has never been made holds none: the app makes the file
  /// the first time it runs, before anything can be drawn.
  ///
  /// - Throws: ``JournalError/unopenable`` if there may be a journal but it
  ///   cannot be opened, such as before the first unlock after a restart, or
  ///   when its schema is another version's; ``JournalError/unavailable`` if
  ///   it cannot be read; and ``JournalError/unreadable`` if it holds an entry
  ///   this version does not know. Then nobody knows whether a card exists.
  public func dailyCards(drawnIn dates: Range<Date>) throws(JournalError) -> [JournalEntry] {
    guard let directory else {
      throw .unopenable
    }

    let file = directory.appending(path: SwiftDataJournalStore.fileName, directoryHint: .notDirectory)
    guard try Self.exists(file) else {
      return []
    }

    let context = try Self.open(file)
    return try SwiftDataJournalStore.entries(SwiftDataJournalStore.dailyDescriptor(drawnIn: dates), in: context)
  }

  // MARK: Private

  private static let logger = Logger(subsystem: "com.creekmasons.ChronoTarot", category: "Journal")

  private let directory: URL?

  /// Whether `file` exists. Only the file system saying that it does not
  /// counts as no; any other failure leaves it unknown.
  private static func exists(_ file: URL) throws(JournalError) -> Bool {
    do {
      return try file.checkResourceIsReachable()
    } catch CocoaError.fileReadNoSuchFile {
      return false
    } catch {
      logger.error("The journal's file could not be looked for: \(error)")
      throw .unopenable
    }
  }

  /// The store in `file`, opened read-only.
  private static func open(_ file: URL) throws(JournalError) -> ModelContext {
    do {
      let schema = SwiftDataJournalStore.schema
      return try ModelContext(JournalContainer.open(schema, through: nil, ModelConfiguration(
        schema: schema,
        url: file,
        allowsSave: false,
        cloudKitDatabase: .none,
      )))
    } catch {
      logger.error("The journal could not be opened to read: \(error)")
      throw .unopenable
    }
  }
}
