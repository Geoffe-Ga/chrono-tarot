import TarotCore
import Testing
import TestSupport
@testable import DeckLibrary

/// How the library's one shared load meets cancellation (#100): a cancelled
/// caller's failure goes to that caller only, one waiter takes the load over,
/// and nothing is left waiting.
///
/// Each caller is a ``Call``, so a test cancels one caller and no other, and
/// a library that never answers one fails the test at its limit.
@Suite(.timeLimit(.minutes(5)))
struct DeckLibraryCancellationTests {
  // MARK: Internal

  @Test
  func `with two waiters only one takes the load over, and the other waits for it`() async throws {
    let source = try CancellableDeckSource(packs: FixtureDeckSource.fixtures("fixture-deck").packs())
    let library = DeckLibrary(source: source)
    let first = Self.request(from: library)
    try await waitUntil("the first request is inside the source") { await source.isHeld }
    let second = Self.request(from: library)
    try await waitUntil("the second request waits") { await library.waitingCount == 1 }
    let third = Self.request(from: library)
    try await waitUntil("the third request waits") { await library.waitingCount == 2 }
    first.cancel()
    #expect(try await first.value("the first request ends") == .failure(CancellableDeckSource.cancelled))
    try await waitUntil("a waiter takes the load over") { await source.calls >= 2 }
    #expect(await library.waitingCount == 1, "one waiter should take over and the other keep waiting")
    await source.release()
    #expect(try await second.value("the second request is answered") == .success("fixture-deck"))
    #expect(try await third.value("the third request is answered") == .success("fixture-deck"))
    #expect(await source.calls == 2)
  }

  @Test
  func `when the waiter that took over is cancelled too, the next one takes over`() async throws {
    let source = try CancellableDeckSource(packs: FixtureDeckSource.fixtures("fixture-deck").packs())
    let library = DeckLibrary(source: source)
    let first = Self.request(from: library)
    try await waitUntil("the first request is inside the source") { await source.isHeld }
    let second = Self.request(from: library)
    try await waitUntil("the second request waits") { await library.waitingCount == 1 }
    let third = Self.request(from: library)
    try await waitUntil("the third request waits") { await library.waitingCount == 2 }
    first.cancel()
    #expect(try await first.value("the first request ends") == .failure(CancellableDeckSource.cancelled))
    // Waiters take over in the order they arrived, so the second is now
    // inside the source.
    try await waitUntil("the second request takes the load over") { await source.calls >= 2 }
    second.cancel()
    #expect(try await second.value("the second request ends") == .failure(CancellableDeckSource.cancelled))
    try await waitUntil("the third request takes the load over") { await source.calls >= 3 }
    await source.release()
    #expect(try await third.value("the third request is answered") == .success("fixture-deck"))
    #expect(await source.calls == 3)
    #expect(await library.waitingCount == 0)
  }

  @Test
  func `when every caller is cancelled each gets the error, and the next caller loads`() async throws {
    let source = try CancellableDeckSource(packs: FixtureDeckSource.fixtures("fixture-deck").packs())
    let library = DeckLibrary(source: source)
    let first = Self.request(from: library)
    try await waitUntil("the first request is inside the source") { await source.isHeld }
    let second = Self.request(from: library)
    try await waitUntil("the second request waits") { await library.waitingCount == 1 }
    second.cancel()
    first.cancel()
    #expect(try await first.value("the first request ends") == .failure(CancellableDeckSource.cancelled))
    #expect(try await second.value("the second request ends") == .failure(CancellableDeckSource.cancelled))
    #expect(await library.waitingCount == 0)
    await source.release()
    #expect(try await Self.request(from: library).value("a later request is answered") == .success("fixture-deck"))
  }

  @Test
  func `a lone caller cancelled during a failing load fails cleanly, and the next call loads`() async throws {
    let source = try CancellableDeckSource(packs: FixtureDeckSource.fixtures("fixture-deck").packs())
    let library = DeckLibrary(source: source)
    let first = Self.request(from: library)
    try await waitUntil("the request is inside the source") { await source.isHeld }
    first.cancel()
    #expect(try await first.value("the first request ends") == .failure(CancellableDeckSource.cancelled))
    await source.release()
    #expect(try await Self.request(from: library).value("a later request is answered") == .success("fixture-deck"))
    #expect(await source.calls == 2)
  }

  // MARK: Private

  private typealias Outcome = Result<String, DeckLibraryError>

  /// Asks `library` for the fixture deck: its identifier, or the error.
  private static func request(from library: DeckLibrary) -> Call<Outcome> {
    Call {
      do {
        return try await .success(library.deck(id: "fixture-deck").manifest.id)
      } catch let error as DeckLibraryError {
        return .failure(error)
      }
    }
  }
}
