public import Foundation
public import Journal

/// A journal in memory whose saves a test steers: it can refuse them while
/// its reads still work, or hold them until the test lets them go, so two
/// draws can be under way at once (FR-DRAW-4, FR-DAY-1).
///
/// A held save also ends when its task is cancelled, so a test that stops
/// early, as one over its time limit does, leaves nothing waiting.
public actor SteeredJournalStore: JournalStore {
  // MARK: Lifecycle

  /// A journal holding `entries`, whose saves work until told otherwise.
  public init(holding entries: [JournalEntry] = []) {
    self.saved = entries
  }

  // MARK: Public

  /// How many saves have been asked for, held and refused ones included.
  public private(set) var saves = 0

  /// Refuses every save from now on as unavailable, or stops refusing them.
  public func refuseSaves(_ refuses: Bool) {
    refusesSaves = refuses
  }

  /// Holds every save from now on until ``release()``.
  public func holdSaves() {
    isHolding = true
  }

  /// Lets every held save go, and holds no more.
  public func release() {
    isHolding = false
    gate.release()
  }

  public func append(_ entry: JournalEntry) async throws(JournalError) {
    saves += 1
    if isHolding {
      await gate.hold()
    }
    guard !refusesSaves else {
      throw .unavailable
    }

    saved.append(entry)
  }

  public func entries() -> [JournalEntry] {
    saved.sorted { $0.precedes($1) }
  }

  public func page(newestFirstFrom offset: Int, limit: Int) -> [JournalEntry] {
    entries().newestFirstPage(from: offset, limit: limit)
  }

  public func setNote(_ note: String?, forEntry id: UUID) throws(JournalError) -> JournalEntry {
    guard let index = saved.firstIndex(where: { $0.id == id }) else {
      throw .missing
    }

    saved[index] = saved[index].withNote(note)
    return saved[index]
  }

  public func delete(_ ids: Set<UUID>) {
    saved.removeAll { ids.contains($0.id) }
  }

  public func deleteAll() {
    saved.removeAll()
  }

  public func count() -> Int {
    saved.count
  }

  public func ids() -> Set<UUID> {
    Set(saved.map(\.id))
  }

  public func holding(_ ids: Set<UUID>) -> [JournalEntry] {
    entries().filter { ids.contains($0.id) }
  }

  public func dailyCards(drawnIn dates: Range<Date>) -> [JournalEntry] {
    entries().dailyCards(drawnIn: dates)
  }

  // MARK: Private

  private var saved: [JournalEntry]
  private var refusesSaves = false
  private var isHolding = false
  private let gate = Gate()
}
