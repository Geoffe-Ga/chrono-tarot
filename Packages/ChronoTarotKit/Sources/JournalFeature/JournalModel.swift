public import Journal
public import Observation

/// The Journal area's state: the saved draws, newest first (FR-JRN-1).
@MainActor
@Observable
public final class JournalModel {
  // MARK: Lifecycle

  /// Creates a model that lists the draws in `store`.
  public init(store: any JournalStore) {
    self.store = store
  }

  // MARK: Public

  /// The saved draws, newest first. Empty until the first `load()`.
  public private(set) var entries: [JournalEntry] = []

  /// Whether the last load failed, so the view can say so (ARCH-9).
  public private(set) var loadFailed = false

  /// Reads the journal again. Call it whenever the Journal area may have
  /// become stale, such as when the wearer navigates, so a draw saved since
  /// the last load shows up (docs/SPEC.md 6.1).
  public func load() async {
    do {
      entries = try await store.entries().reversed()
      loadFailed = false
    } catch {
      loadFailed = true
    }
  }

  // MARK: Private

  private let store: any JournalStore
}
