import CoreData
import Foundation
import SwiftData
import Testing
@testable import Journal

/// A store as a later version of the app would leave it: the journal's own
/// model with one optional field more, which Core Data could carry back and
/// forth by itself if a reader let it.
///
/// It is written with Core Data, not with a second `@Model` class named
/// `Entry`, for the reason `UnplannedSchema` gives.
enum NewerSchema {
  /// Writes an empty store of that schema at `url`, and closes it.
  static func writeStore(at url: URL) throws {
    let current = try #require(NSManagedObjectModel.makeManagedObjectModel(for: JournalSchema.models))
    let model = try #require(current.copy() as? NSManagedObjectModel)
    let entity = try #require(model.entitiesByName["Entry"])
    let added = NSAttributeDescription()
    added.name = "addedLater"
    added.attributeType = .stringAttributeType
    added.isOptional = true
    entity.properties.append(added)

    let coordinator = NSPersistentStoreCoordinator(managedObjectModel: model)
    let store = try coordinator.addPersistentStore(type: .sqlite, at: url)
    try coordinator.remove(store)
  }
}
