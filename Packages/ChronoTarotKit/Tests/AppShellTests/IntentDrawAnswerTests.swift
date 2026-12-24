import DrawService
import Foundation
import Journal
import TarotCore
import Testing
import TestSupport
@testable import AppShell

/// What the "Draw a card" intent says for each way a draw can end
/// (FR-SYS-1): the card as VoiceOver names it, which way up it lies, whether
/// it was saved, and the meaning for that way up.
@MainActor
struct IntentDrawAnswerTests {
  // MARK: Internal

  @Test
  func `a saved card is answered with its name, its orientation and that orientation's meaning`() async throws {
    #expect(try await Self.answer(.upright, saveError: nil) == "La Force, upright. Upright meaning for major.08.")
    #expect(try await Self.answer(.reversed, saveError: nil) == "La Force, reversed. Reversed meaning for major.08.")
  }

  /// SPEC 8.5: major.13 is printed untitled in the fixture deck, numbered
  /// XIII, and is spoken by its position's name.
  @Test
  func `an untitled card is named as VoiceOver names it, never by its numeral`() async throws {
    let answer = try await Self.answer(.upright, saveError: nil, of: "major.13")
    #expect(answer == "Title major.13, upright. Upright meaning for major.13.")
  }

  @Test(arguments: [JournalError.unavailable, .duplicate, .unreadable, .missing])
  func `a card the journal did not save is answered as not saved, before its meaning`(
    _ error: JournalError,
  ) async throws {
    #expect(try await Self.answer(.upright, saveError: error)
      == "La Force, upright. Not saved to the journal. Upright meaning for major.08.")
    #expect(try await Self.answer(.reversed, saveError: error)
      == "La Force, reversed. Not saved to the journal. Reversed meaning for major.08.")
  }

  @Test
  func `a journal that would not open is said to be the reason, and to be unchanged`() async throws {
    let reason = "Not saved, because your journal couldn't be opened. It hasn't been changed."
    #expect(try await Self.answer(.upright, saveError: .unopenable)
      == "La Force, upright. \(reason) Upright meaning for major.08.")
    #expect(try await Self.answer(.reversed, saveError: .unopenable)
      == "La Force, reversed. \(reason) Reversed meaning for major.08.")
  }

  // MARK: Private

  /// The answer's English for the fixture deck's card at `position`, lying
  /// `orientation`, whose save ended with `saveError`.
  private static func answer(
    _ orientation: Orientation,
    saveError: JournalError?,
    of position: String = "major.08",
  ) async throws -> String {
    let service = try FixedDrawService(
      position: #require(CardPosition(rawValue: position)),
      orientation: orientation,
      saveError: saveError,
    )
    return await String(localized: IntentDraws(service: service).draw())
  }
}
