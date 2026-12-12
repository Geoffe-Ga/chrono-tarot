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
  /// become stale, such as when the wearer navigates or a draw is saved, so
  /// a draw saved since the last load shows up (docs/SPEC.md 6.1).
  ///
  /// A load whose task was cancelled, or that a newer load started after,
  /// changes nothing when its read answers: a store need not answer reads in
  /// the order they were made, and an older answer must not replace a newer.
  public func load() async {
    latestLoad += 1
    let load = latestLoad
    let read: Result<[JournalEntry], JournalError>
    do {
      read = try await .success(store.entries())
    } catch {
      read = .failure(error)
    }
    guard !Task.isCancelled, load == latestLoad else {
      return
    }

    switch read {
    case let .success(saved):
      entries = saved.reversed()
      loadFailed = false

    case .failure:
      loadFailed = true
    }
  }

  // MARK: Private

  private let store: any JournalStore

  /// The number of the last load started, so an older load can tell it was
  /// overtaken.
  @ObservationIgnored private var latestLoad = 0
}
