import Testing
import TestSupport

/// The package's one wait: it ends when its condition holds or its task is
/// cancelled, and says which.
@Suite(.timeLimit(.minutes(1)))
struct WaitUntilTests {
  @Test
  func `it returns once its condition holds, having asked until then`() async throws {
    var asked = 0
    try await waitUntil("asked three times") {
      asked += 1
      return asked == 3
    }
    #expect(asked == 3)
  }

  /// A return would let the test go on as if the condition had been met.
  @Test
  func `cancelled before its condition holds, it throws what it waited for`() async {
    let wait = Call { try await waitUntil("pigs fly") { false } }
    wait.cancel()
    let error = await #expect(throws: UnmetCondition.self) { try await wait.value("the wait ends") }
    #expect(error == UnmetCondition("pigs fly"))
    #expect(error.map(String.init(describing:)) == "cancelled while waiting until pigs fly")
  }

  @Test
  func `a condition that holds is met, cancelled or not`() async throws {
    let gate = Gate()
    let wait = Call {
      await gate.hold()
      try await waitUntil("nothing") { true }
      return Task.isCancelled
    }
    wait.cancel()
    #expect(try await wait.value("the wait ends"), "it was cancelled, and still returned")
  }
}
