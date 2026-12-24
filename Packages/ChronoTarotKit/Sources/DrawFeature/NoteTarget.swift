public import Foundation

/// The note card detail's editor is open on: the journal entry the drawn
/// card was saved as, and its note when the editor opened (FR-DRAW-6). The
/// editor itself is JournalFeature's, which AppShell builds from this
/// (ARCH-1, docs/adr/0026).
public struct NoteTarget: Hashable, Identifiable, Sendable {
  // MARK: Lifecycle

  /// The note of the entry `entryID`, which is `note` now.
  public init(entryID: UUID, note: String?) {
    self.entryID = entryID
    self.note = note
  }

  // MARK: Public

  /// The journal entry whose note this is.
  public let entryID: UUID

  /// Its note when the editor opened, or `nil` for none.
  public let note: String?

  public var id: UUID {
    entryID
  }
}
