import Foundation
import TarotCore
import Testing
import TestSupport
@testable import DeckLibrary

/// How the library's one shared load meets cancellation (#100): a cancelled
/// caller's failure goes to that caller only, one waiter takes the load over,
/// and nothing is left waiting.
///
/// Each caller runs in its own `Task` because the test must cancel one caller
/// and not the others, and only a task handle can. Every task is awaited
/// before the test ends, so none outlives it.
struct DeckLibraryCancellationTests {
  // MARK: Internal

  @Test
  func `with two waiters only one takes the load over, and the other waits for it`() async throws {
    let source = try CancellableDeckSource(packs: FixtureDeckSource.fixtures("fixture-deck").packs())
    let library = DeckLibrary(source: source)
    let first = Task { await Self.outcome(of: library) }
    await Self.until { await source.isHeld }
    let second = Task { await Self.outcome(of: library) }
    await Self.until { await library.waitingCount == 1 }
    let third = Task { await Self.outcome(of: library) }
    await Self.until { await library.waitingCount == 2 }
    first.cancel()
    #expect(await first.value == .failure(CancellableDeckSource.cancelled))
    await Self.until { await source.calls >= 2 }
    #expect(await library.waitingCount == 1, "one waiter should take over and the other keep waiting")
    await source.release()
    #expect(await second.value == .success("fixture-deck"))
    #expect(await third.value == .success("fixture-deck"))
    #expect(await source.calls == 2)
  }

  @Test
  func `when the waiter that took over is cancelled too, the next one takes over`() async throws {
    let source = try CancellableDeckSource(packs: FixtureDeckSource.fixtures("fixture-deck").packs())
    let library = DeckLibrary(source: source)
    let first = Task { await Self.outcome(of: library) }
    await Self.until { await source.isHeld }
    let second = Task { await Self.outcome(of: library) }
    await Self.until { await library.waitingCount == 1 }
    let third = Task { await Self.outcome(of: library) }
    await Self.until { await library.waitingCount == 2 }
    first.cancel()
    _ = await first.value
    // Waiters take over in the order they arrived, so the second is now
    // inside the source.
    await Self.until { await source.calls >= 2 }
    second.cancel()
    #expect(await second.value == .failure(CancellableDeckSource.cancelled))
    await Self.until { await source.calls >= 3 }
    await source.release()
    #expect(await third.value == .success("fixture-deck"))
    #expect(await source.calls == 3)
    #expect(await library.waitingCount == 0)
  }

  @Test
  func `when every caller is cancelled each gets the error, and the next caller loads`() async throws {
    let source = try CancellableDeckSource(packs: FixtureDeckSource.fixtures("fixture-deck").packs())
    let library = DeckLibrary(source: source)
    let first = Task { await Self.outcome(of: library) }
    await Self.until { await source.isHeld }
    let second = Task { await Self.outcome(of: library) }
    await Self.until { await library.waitingCount == 1 }
    second.cancel()
    first.cancel()
    #expect(await first.value == .failure(CancellableDeckSource.cancelled))
    #expect(await second.value == .failure(CancellableDeckSource.cancelled))
    #expect(await library.waitingCount == 0)
    await source.release()
    #expect(await Self.outcome(of: library) == .success("fixture-deck"))
  }

  @Test
  func `a lone caller cancelled during a failing load fails cleanly, and the next call loads`() async throws {
    let source = try CancellableDeckSource(packs: FixtureDeckSource.fixtures("fixture-deck").packs())
    let library = DeckLibrary(source: source)
    let first = Task { await Self.outcome(of: library) }
    await Self.until { await source.isHeld }
    first.cancel()
    #expect(await first.value == .failure(CancellableDeckSource.cancelled))
    await source.release()
    #expect(await Self.outcome(of: library) == .success("fixture-deck"))
    #expect(await source.calls == 2)
  }

  // MARK: Private

  /// The fixture deck's identifier from `library`, or the error.
  private static func outcome(of library: DeckLibrary) async -> Result<String, DeckLibraryError> {
    do {
      return try await .success(library.deck(id: "fixture-deck").manifest.id)
    } catch {
      return .failure(error)
    }
  }

  /// Yields until `condition` holds. The order of events is forced this way,
  /// never by sleeping.
  private static func until(_ condition: () async -> Bool) async {
    while await !condition() {
      await Task.yield()
    }
  }
}
