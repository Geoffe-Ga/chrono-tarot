import Testing
import TestSupport

/// Where the test doubles hold calls: each goes when it is released, or when
/// its task is cancelled, and no other goes with it.
@Suite(.timeLimit(.minutes(5)))
struct GateTests {
  // MARK: Internal

  @Test
  func `held calls go oldest or newest first, one at a time`() async throws {
    let gate = Gate()
    #expect(!gate.isHeld)
    let calls = try await Self.hold(3, at: gate)
    gate.releaseOldest()
    try await calls[0].value("the oldest call goes")
    #expect(gate.heldCount == 2)
    gate.releaseNewest()
    try await calls[2].value("the newest call goes")
    #expect(gate.heldCount == 1)
    gate.release()
    try await calls[1].value("the last call goes")
    #expect(!gate.isHeld)
  }

  @Test
  func `a release lets go every call held, and holds the next`() async throws {
    let gate = Gate()
    let calls = try await Self.hold(2, at: gate)
    gate.release()
    for call in calls {
      try await call.value("a released call goes")
    }
    #expect(!gate.isOpen)
    _ = try await Self.hold(1, at: gate)
  }

  @Test
  func `an open gate lets its calls go, and holds no more`() async throws {
    let gate = Gate()
    let held = try await Self.hold(1, at: gate)
    gate.open()
    try await held[0].value("the held call goes")
    #expect(gate.isOpen)
    try await Call { await gate.hold() }.value("a later call is not held")
    #expect(!gate.isHeld)
  }

  @Test
  func `a call whose task is cancelled goes, and the others stay held`() async throws {
    let gate = Gate()
    let calls = try await Self.hold(2, at: gate)
    calls[0].cancel()
    try await calls[0].value("the cancelled call goes")
    #expect(gate.heldCount == 1)
    gate.releaseOldest()
    try await calls[1].value("the other call goes")
  }

  /// A double says that it is holding its next call, then holds it. A test
  /// on the same actor must not find the call made and not yet held.
  @Test
  @MainActor
  func `a call is counted before its caller's actor does anything else`() async throws {
    let gate = Gate()
    var isMade = false
    let call = Call { @MainActor in
      isMade = true
      await gate.hold()
    }
    try await waitUntil("the call is made") { isMade }
    #expect(gate.isHeld)
    call.cancel()
  }

  @Test
  func `a call made in a task already cancelled is not held`() async {
    let gate = Gate()
    await withTaskGroup(of: Void.self) { group in
      group.cancelAll()
      group.addTask { await gate.hold() }
    }
    #expect(!gate.isHeld)
  }

  @Test
  func `a call held past cancellation goes only when it is released`() async throws {
    let gate = Gate()
    let call = Call { await gate.hold(pastCancellation: true) }
    try await waitUntil("the call is held") { gate.isHeld }
    call.cancel()
    #expect(gate.isHeld)
    gate.release()
    try await call.value("the released call goes")
  }

  @Test
  func `letting go when nothing is held does nothing`() async throws {
    let gate = Gate()
    gate.release()
    gate.releaseOldest()
    gate.releaseNewest()
    let calls = try await Self.hold(1, at: gate)
    gate.release()
    try await calls[0].value("the held call goes")
  }

  // MARK: Private

  /// Makes `count` calls that `gate` holds, in order.
  private static func hold(_ count: Int, at gate: Gate) async throws -> [Call<Void>] {
    var calls: [Call<Void>] = []
    for number in 1 ... count {
      calls.append(Call { await gate.hold() })
      try await waitUntil("call \(number) is held") { gate.heldCount == number }
    }
    return calls
  }
}
