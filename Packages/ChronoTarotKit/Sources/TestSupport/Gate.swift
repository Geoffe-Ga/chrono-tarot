import Synchronization

/// Where a test double holds the calls made to it until the test lets them
/// go, so a test can act while a call is under way.
///
/// A held call also ends when its task is cancelled. A test over its time
/// limit is cancelled with everything it started, so no call is left holding
/// the run up.
public final class Gate: Sendable {
  // MARK: Lifecycle

  /// A closed gate, with nothing held at it.
  public init() {
    // Every stored property starts at its declared value.
  }

  // MARK: Public

  /// How many calls are being held.
  public var heldCount: Int {
    state.withLock { $0.held.count }
  }

  /// Whether any call is being held.
  public var isHeld: Bool {
    heldCount > 0
  }

  /// Whether the gate has been opened, and so holds nothing.
  public var isOpen: Bool {
    state.withLock { $0.isOpen }
  }

  /// Holds the calling task until it is released or cancelled, or not at all
  /// if the gate is open. The call is counted before the caller's actor runs
  /// anything else, because the wait runs on that actor (`isolation`).
  ///
  /// With `pastCancellation` the call stays held when its task is cancelled,
  /// as in a store that ignores cancellation. Make such a call through
  /// ``Call``, which the test can stop waiting for.
  public func hold(pastCancellation: Bool = false, isolation: isolated (any Actor)? = #isolation) async {
    let ticket = state.withLock { state in
      state.issued += 1
      return state.issued
    }
    await withTaskCancellationHandler {
      // A closure stays on the caller's actor only if it captures it.
      _ = isolation
      await withCheckedContinuation { continuation in
        let isWaiting = state.withLock { state in
          // Asked under the lock. A task cancelled before this is seen here,
          // and one cancelled after it finds its call in the list.
          guard !state.isOpen, pastCancellation || !Task.isCancelled else {
            return false
          }

          state.held.append((ticket, continuation))
          return true
        }
        if !isWaiting {
          continuation.resume()
        }
      }
    } onCancel: {
      if !pastCancellation {
        release { held in held.firstIndex { $0.ticket == ticket } }
      }
    }
  }

  /// Lets every call held now go, and holds the next ones.
  public func release() {
    let released = state.withLock { state in
      defer { state.held = [] }
      return state.held
    }
    for call in released {
      call.continuation.resume()
    }
  }

  /// Lets the call held longest go, if any is held.
  public func releaseOldest() {
    release { $0.indices.first }
  }

  /// Lets the call held last go, if any is held.
  public func releaseNewest() {
    release { $0.indices.last }
  }

  /// Lets every held call go, and holds no other.
  public func open() {
    state.withLock { $0.isOpen = true }
    release()
  }

  // MARK: Private

  private typealias Held = (ticket: Int, continuation: CheckedContinuation<Void, Never>)

  private struct State {
    var held: [Held] = []
    var issued = 0
    var isOpen = false
  }

  private let state = Mutex(State())

  /// Lets go the call at the index `choose` picks, if it picks one.
  private func release(_ choose: ([Held]) -> Int?) {
    let released = state.withLock { state in
      choose(state.held).map { state.held.remove(at: $0) }
    }
    released?.continuation.resume()
  }
}
