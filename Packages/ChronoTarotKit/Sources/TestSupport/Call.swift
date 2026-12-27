import Synchronization

/// A call made in a task of its own, which a test can cancel alone and can
/// stop waiting for.
///
/// It is for code whose wait ignores cancellation on purpose, such as the
/// deck library's queue and the draw service's. `async let` and a task group
/// wait for their children however the test ends, so with either one, a queue
/// that never frees its turn would hang the run past any time limit. A test
/// that waits for a `Call` fails at its limit instead, and leaves it behind.
public final class Call<Value: Sendable>: Sendable {
  // MARK: Lifecycle

  /// Starts `work`.
  public init(_ work: @escaping @Sendable () async throws -> Value) {
    let answered = Answer()
    self.answer = answered
    self.task = Task {
      let result: Result<Value, any Error>
      do {
        result = try await .success(work())
      } catch {
        result = .failure(error)
      }
      answered.result.withLock { $0 = result }
    }
  }

  deinit {
    task.cancel()
  }

  // MARK: Public

  /// Cancels the call, and nothing else.
  public func cancel() {
    task.cancel()
  }

  /// What the call returned, once it has.
  ///
  /// - Parameters:
  ///   - what: What the call ending means, to follow "until", such as "the
  ///     second request is answered".
  ///   - isolation: The actor the wait runs on: the caller's.
  /// - Throws: What the call threw, or ``UnmetCondition`` if the waiting task
  ///   is cancelled first.
  public func value(_ what: String, isolation _: isolated (any Actor)? = #isolation) async throws -> Value {
    guard let result = answer.result.withLock({ $0 }) else {
      try await waitUntil(what) { answer.result.withLock { $0 != nil } }
      return try await value(what)
    }

    return try result.get()
  }

  // MARK: Private

  /// Where the task leaves its result. The task holds this and not the call,
  /// so a call the test has let go of is cancelled.
  private final class Answer: Sendable {
    let result = Mutex<Result<Value, any Error>?>(nil)
  }

  private let answer: Answer
  private let task: Task<Void, Never>
}
