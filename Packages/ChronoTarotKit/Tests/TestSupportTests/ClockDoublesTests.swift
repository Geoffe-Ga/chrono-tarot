import Testing
@testable import TestSupport

/// The clocks tests inject in place of `ContinuousClock` (docs/SPEC.md 9.3):
/// both answer a sleep at once, and the recording clock also remembers what
/// each sleep asked for.
struct ClockDoublesTests {
  // MARK: Internal

  @Test
  func `the immediate clock answers a sleep at once and never moves`() async throws {
    let clock = ImmediateClock()
    let before = clock.now
    try await clock.sleep(for: .seconds(60))
    #expect(clock.now == before)
    #expect(clock.minimumResolution == .zero)
  }

  @Test
  func `the immediate clock throws when its task is cancelled, as a real clock does`() async {
    let outcome = await Self.sleepCancelled(on: ImmediateClock())
    #expect(outcome == .cancelled)
  }

  @Test
  func `the recording clock records each sleep it is asked for, in order`() async throws {
    let clock = RecordingClock()
    try await clock.sleep(for: .milliseconds(800))
    try await clock.sleep(for: .seconds(2))
    #expect(await clock.sleeps == [.milliseconds(800), .seconds(2)])
    #expect(clock.now == clock.now.advanced(by: .zero))
    #expect(clock.minimumResolution == .zero)
  }

  @Test
  func `the recording clock throws when its task is cancelled, and records nothing`() async {
    let clock = RecordingClock()
    let outcome = await Self.sleepCancelled(on: clock)
    #expect(outcome == .cancelled)
    #expect(await clock.sleeps.isEmpty)
  }

  @Test
  func `a test instant measures durations and orders by its offset`() {
    let start = TestInstant.zero
    let later = start.advanced(by: .seconds(3))
    #expect(start < later)
    #expect(start.duration(to: later) == .seconds(3))
  }

  // MARK: Private

  /// How a sleep ended.
  private enum Outcome: Equatable {
    case slept
    case cancelled
  }

  /// Sleeps on `clock` in a task that is cancelled before it starts.
  private static func sleepCancelled(on clock: some Clock<Duration>) async -> Outcome {
    await withTaskGroup(of: Outcome.self) { group in
      group.cancelAll()
      group.addTask {
        do {
          try await clock.sleep(for: .seconds(1))
          return .slept
        } catch {
          return .cancelled
        }
      }
      return await group.next() ?? .slept
    }
  }
}
