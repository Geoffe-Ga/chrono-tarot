import CoreData
import Foundation

/// A store written by a schema the migration plan does not know: an `Entry`
/// entity, as the journal's is named, whose `drawnAt` is text where the
/// journal stores a date, as a damaged or foreign build might have written.
///
/// It is written with Core Data and a model built here, not with a second
/// `@Model` class named `Entry`: SwiftData maps an entity's name to one
/// class for the whole process, and two classes of one name make the
/// journal's own tests crash when they run side by side.
enum UnplannedSchema {
  /// Writes one such row into a new SQLite store at `url`, and closes it.
  static func writeStore(at url: URL) throws {
    let drawnAt = NSAttributeDescription()
    drawnAt.name = "drawnAt"
    drawnAt.attributeType = .stringAttributeType
    let entity = NSEntityDescription()
    entity.name = "Entry"
    entity.properties = [drawnAt]
    let model = NSManagedObjectModel()
    model.entities = [entity]

    let coordinator = NSPersistentStoreCoordinator(managedObjectModel: model)
    let store = try coordinator.addPersistentStore(type: .sqlite, at: url)
    let context = NSManagedObjectContext(.privateQueue)
    context.persistentStoreCoordinator = coordinator
    try context.performAndWait {
      let row = NSEntityDescription.insertNewObject(forEntityName: "Entry", into: context)
      row.setValue("not a date", forKey: "drawnAt")
      try context.save()
    }
    try coordinator.remove(store)
  }
}
