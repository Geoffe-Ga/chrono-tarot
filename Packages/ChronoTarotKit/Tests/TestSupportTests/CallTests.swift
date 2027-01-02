import Journal
import Testing
import TestSupport

/// A call a test can stop waiting for, whatever the call does.
@Suite(.timeLimit(.minutes(5)))
struct CallTests {
  /// The work and the test share an actor, so the first answer is always one
  /// the test has to wait for.
  @Test
  @MainActor
  func `it gives what its work returned, as often as it is asked, or threw`() async throws {
    let call = Call { @MainActor in 7 }
    #expect(try await call.value("the call ends") == 7)
    #expect(try await call.value("the call ends") == 7)
    let failing = Call { throw JournalError.missing }
    await #expect(throws: JournalError.missing) { try await failing.value("the call ends") }
  }

  /// As when a queue in the app never frees its turn: `async let` or a task
  /// group would wait for it for ever.
  @Test
  func `a test cancelled while it waits for a call that never ends stops waiting`() async throws {
    let gate = Gate()
    let stuck = Call { await gate.hold(pastCancellation: true) }
    try await waitUntil("the call is held") { gate.isHeld }
    let waiting = Call { try await stuck.value("the call ends") }
    waiting.cancel()
    await #expect(throws: UnmetCondition("the call ends")) { try await waiting.value("the wait ends") }
    #expect(gate.isHeld, "the call itself is still stuck")
    gate.release()
  }

  @Test
  func `a call nothing waits for any more is cancelled`() async throws {
    let gate = Gate()
    do {
      let call = Call { await gate.hold() }
      try await waitUntil("the call is held") { gate.isHeld }
      _ = call
    }
    try await waitUntil("the call let go of is cancelled") { !gate.isHeld }
  }
}
