import Foundation
import Journal

/// One protection the store asked for: what, with which class, and whether
/// the store's file existed when it asked. `JournalFileProtectionTests`
/// records these through `SwiftDataJournalStore.onDisk(in:protect:)`.
struct ProtectionCall {
  // MARK: Lifecycle

  init(_ url: URL, _ protection: FileProtectionType, in directory: URL) {
    self.url = url
    self.protection = protection
    let store = directory.appending(path: SwiftDataJournalStore.fileName)
    self.storeExisted = FileManager.default.fileExists(atPath: store.path(percentEncoded: false))
  }

  // MARK: Internal

  let url: URL
  let protection: FileProtectionType
  let storeExisted: Bool
}
