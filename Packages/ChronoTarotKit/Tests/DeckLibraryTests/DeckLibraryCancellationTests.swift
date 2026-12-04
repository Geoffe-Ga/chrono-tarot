import TarotCore
import Testing
import TestSupport
@testable import DeckLibrary

/// How the library's one shared load meets cancellation (#100): a cancelled
/// caller's failure goes to that caller only, one waiter takes the load over,
/// and nothing is left waiting.
///
/// Each caller that a test cancels is the only child of its own task group,
/// so `cancelAll()` on that group cancels that caller and no other. The groups
/// nest, and the innermost body drives the order of events.
struct DeckLibraryCancellationTests {
  // MARK: Internal

  @Test
  func `with two waiters only one takes the load over, and the other waits for it`() async throws {
    let source = try CancellableDeckSource(packs: FixtureDeckSource.fixtures("fixture-deck").packs())
    let library = DeckLibrary(source: source)
    await withTaskGroup(of: Outcome.self) { waiters in
      await withTaskGroup(of: Outcome.self) { first in
        first.addTask { await Self.outcome(of: library) }
        await Self.until("the first request is inside the source") { await source.isHeld }
        waiters.addTask { await Self.outcome(of: library) }
        await Self.until("the second request waits") { await library.waitingCount == 1 }
        waiters.addTask { await Self.outcome(of: library) }
        await Self.until("the third request waits") { await library.waitingCount == 2 }
        first.cancelAll()
        #expect(await first.next() == .failure(CancellableDeckSource.cancelled))
      }
      await Self.until("a waiter takes the load over") { await source.calls >= 2 }
      #expect(await library.waitingCount == 1, "one waiter should take over and the other keep waiting")
      await source.release()
      var outcomes: [Outcome] = []
      for await outcome in waiters {
        outcomes.append(outcome)
      }
      #expect(outcomes == [.success("fixture-deck"), .success("fixture-deck")])
    }
    #expect(await source.calls == 2)
  }

  @Test
  func `when the waiter that took over is cancelled too, the next one takes over`() async throws {
    let source = try CancellableDeckSource(packs: FixtureDeckSource.fixtures("fixture-deck").packs())
    let library = DeckLibrary(source: source)
    await withTaskGroup(of: Outcome.self) { third in
      await withTaskGroup(of: Outcome.self) { second in
        await withTaskGroup(of: Outcome.self) { first in
          first.addTask { await Self.outcome(of: library) }
          await Self.until("the first request is inside the source") { await source.isHeld }
          second.addTask { await Self.outcome(of: library) }
          await Self.until("the second request waits") { await library.waitingCount == 1 }
          third.addTask { await Self.outcome(of: library) }
          await Self.until("the third request waits") { await library.waitingCount == 2 }
          first.cancelAll()
          #expect(await first.next() == .failure(CancellableDeckSource.cancelled))
        }
        // Waiters take over in the order they arrived, so the second is now
        // inside the source.
        await Self.until("the second request takes the load over") { await source.calls >= 2 }
        second.cancelAll()
        #expect(await second.next() == .failure(CancellableDeckSource.cancelled))
      }
      await Self.until("the third request takes the load over") { await source.calls >= 3 }
      await source.release()
      #expect(await third.next() == .success("fixture-deck"))
    }
    #expect(await source.calls == 3)
    #expect(await library.waitingCount == 0)
  }

  @Test
  func `when every caller is cancelled each gets the error, and the next caller loads`() async throws {
    let source = try CancellableDeckSource(packs: FixtureDeckSource.fixtures("fixture-deck").packs())
    let library = DeckLibrary(source: source)
    await withTaskGroup(of: Outcome.self) { second in
      await withTaskGroup(of: Outcome.self) { first in
        first.addTask { await Self.outcome(of: library) }
        await Self.until("the first request is inside the source") { await source.isHeld }
        second.addTask { await Self.outcome(of: library) }
        await Self.until("the second request waits") { await library.waitingCount == 1 }
        second.cancelAll()
        first.cancelAll()
        #expect(await first.next() == .failure(CancellableDeckSource.cancelled))
      }
      #expect(await second.next() == .failure(CancellableDeckSource.cancelled))
    }
    #expect(await library.waitingCount == 0)
    await source.release()
    #expect(await Self.outcome(of: library) == .success("fixture-deck"))
  }

  @Test
  func `a lone caller cancelled during a failing load fails cleanly, and the next call loads`() async throws {
    let source = try CancellableDeckSource(packs: FixtureDeckSource.fixtures("fixture-deck").packs())
    let library = DeckLibrary(source: source)
    await withTaskGroup(of: Outcome.self) { first in
      first.addTask { await Self.outcome(of: library) }
      await Self.until("the request is inside the source") { await source.isHeld }
      first.cancelAll()
      #expect(await first.next() == .failure(CancellableDeckSource.cancelled))
    }
    await source.release()
    #expect(await Self.outcome(of: library) == .success("fixture-deck"))
    #expect(await source.calls == 2)
  }

  // MARK: Private

  private typealias Outcome = Result<String, DeckLibraryError>

  /// How many times `until` polls before it gives up. A condition that holds
  /// in a correct library holds within a few polls; the bound only turns a
  /// library that never gets there into a failure instead of a hang.
  private static let pollLimit = 100_000

  /// The fixture deck's identifier from `library`, or the error.
  private static func outcome(of library: DeckLibrary) async -> Outcome {
    do {
      return try await .success(library.deck(id: "fixture-deck").manifest.id)
    } catch {
      return .failure(error)
    }
  }

  /// Yields until `condition` holds, polling at most `pollLimit` times, and
  /// records a failure naming `what` if it never does. The order of events is
  /// forced this way, never by sleeping or by the wall clock.
  private static func until(_ what: String, _ condition: () async -> Bool) async {
    for _ in 0 ..< pollLimit {
      if await condition() {
        return
      }
      await Task.yield()
    }
    Issue.record("gave up after \(pollLimit) polls waiting until \(what)")
  }
}
