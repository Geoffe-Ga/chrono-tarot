/// Waits, yielding to other tasks, until `condition` holds.
///
/// This is the one loop the package's tests wait in (docs/SPEC.md QE-7). The
/// order of events is forced by polling for it, never by sleeping or by the
/// wall clock. It has no limit of its own: the suite's time limit cancels the
/// test's task, and the wait then ends.
///
/// It throws rather than returns when that happens, so a test cannot go on as
/// if the condition had been met: whatever it checked next would fail, or
/// pass, for the wrong reason. The error is ``UnmetCondition`` and not
/// `CancellationError`, so no version of Swift Testing can take the failure
/// for a test that was called off. A test over its limit is reported as that,
/// by name; Swift Testing 6.2 does not print the error as well.
///
/// - Parameters:
///   - what: What is waited for, to follow "until", such as "the read is
///     held".
///   - isolation: The actor the wait runs on: the caller's.
///   - condition: Whether it has happened. It is asked again after each yield.
/// - Throws: ``UnmetCondition`` if the waiting task is cancelled while the
///   condition does not hold, or what `condition` throws.
public func waitUntil(
  _ what: String,
  isolation _: isolated (any Actor)? = #isolation,
  _ condition: () async throws -> Bool,
) async throws {
  while try await !condition() {
    guard !Task.isCancelled else {
      throw UnmetCondition(what)
    }

    await Task.yield()
  }
}
