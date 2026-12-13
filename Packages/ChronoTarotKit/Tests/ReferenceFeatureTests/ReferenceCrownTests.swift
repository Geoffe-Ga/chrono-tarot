import Settings
import TarotCore
import Testing
import TestSupport
@testable import ReferenceFeature

/// In a group, the Digital Crown steps card to card with a detent (UX-4,
/// UX-5). The list binds its scroll position to the model's focused card,
/// and the model decides when the detent plays (ARCH-12).
@MainActor
struct ReferenceCrownTests {
  // MARK: Internal

  @Test
  func `stepping through a group's cards plays one detent for each card after the first`() async throws {
    let model = try await ReferenceModels.loaded()
    model.open(.major)
    for row in model.rows(in: .major).prefix(4) {
      model.focusedCard = row.position
    }
    #expect(model.focusedCard == model.rows(in: .major)[3].position)
    #expect(model.stepFeedback == 3)
  }

  @Test
  func `opening a group starts its list with no card in focus, so its first card plays no detent`() async throws {
    let model = try await ReferenceModels.loaded()
    model.open(.major)
    model.focusedCard = try Self.position("major.00")
    model.focusedCard = try Self.position("major.01")
    #expect(model.stepFeedback == 1)
    model.path = []
    model.open(.cups)
    #expect(model.focusedCard == nil)
    #expect(model.stepFeedback == 1, "the count runs on, so its next change is always a new detent")
    model.focusedCard = try Self.position("cups.01")
    #expect(model.stepFeedback == 1, "the new list settling on its first card is not a step")
  }

  @Test
  func `a step only moves focus: it opens nothing and records no card as viewed`() async throws {
    let recents = InMemorySettingsStore()
    let model = try await ReferenceModels.loaded(recents: recents)
    model.open(.major)
    model.focusedCard = try Self.position("major.00")
    model.focusedCard = try Self.position("major.01")
    #expect(model.path == [.group(.major)])
    #expect(model.recentRows.isEmpty)
    await model.saveRecents()
    #expect(await recents.list(.recentCards).isEmpty)
  }

  /// The decision is the model's, tested with no view drawn and no
  /// environment change observed.
  @Test
  func `no detent plays for a move while the screen is dimmed in Always On`() async throws {
    let model = try await ReferenceModels.loaded()
    model.open(.major)
    model.focusedCard = try Self.position("major.00")
    model.noteAlwaysOn(true)
    model.focusedCard = try Self.position("major.01")
    #expect(model.stepFeedback == 0)
    #expect(try model.focusedCard == Self.position("major.01"), "a dimmed move still moves focus")
    model.noteAlwaysOn(false)
    model.focusedCard = try Self.position("major.02")
    #expect(model.stepFeedback == 1)
  }

  // The tests below pin wiring in the views' source, because no behaviour
  // reaches it: drawing a page off screen fires no `onChange` (and drawing
  // ReferenceView hung the watchOS 27 test run), `sensoryFeedback` plays
  // nothing a test can observe, and `destination(for:)` returns an opaque
  // view whose binding a test cannot take out. Each line is matched whole
  // after trimming, so reindenting or moving a line keeps the pin, and
  // changing what it passes breaks it. The decisions behind the wiring are
  // the model's, and the tests above check them with no view drawn.

  /// The page tells the model the dimming it reads from its environment, as
  /// it changes and when the page appears.
  @Test
  func `the page tells its model whether the screen is dimmed in Always On`() throws {
    for line in [
      "@Environment(\\.isLuminanceReduced) private var isLuminanceReduced",
      ".onChange(of: isLuminanceReduced, initial: true) { model.noteAlwaysOn(isLuminanceReduced) }",
    ] {
      let present = try Self.has(line, in: "ReferenceView.swift")
      #expect(present, "ReferenceView.swift must have \(line) as a line of its own")
    }
  }

  /// The list's scroll position is the model's focus through a key-path
  /// binding, the same binding on every redraw, as Draw binds its own.
  @Test
  func `the list binds the model's focus directly, never through a binding rebuilt on each redraw`() throws {
    let binds = try Self.has("focus: $model.focusedCard,", in: "ReferenceView.swift")
    #expect(binds, "ReferenceView.swift must bind focus: $model.focusedCard, as a line of its own")
    for closureBinding in ["Binding {", "Binding(get:"] {
      let built = try Self.count(closureBinding, in: "ReferenceView.swift")
      #expect(built == 0, "no binding built from closures: \(built) lines with \(closureBinding)")
    }
  }

  @Test
  func `the group's list lays out, and plays the detent once, on the list, never on a row`() throws {
    let onList = try Self.count(".sensoryFeedback(", in: "ReferenceCardList.swift")
    #expect(onList == 1, "the list plays feedback on \(onList) lines")
    let detent = try Self.has(".sensoryFeedback(Haptics.step, trigger: stepFeedback)", in: "ReferenceCardList.swift")
    #expect(detent, "the list plays Haptics.step on the model's count of steps")
    let onRow = try Self.count(".sensoryFeedback(", in: "ReferenceCardRowView.swift")
    #expect(onRow == 0, "a row plays feedback on \(onRow) lines")
  }

  // MARK: Private

  private static func position(_ raw: String) throws -> CardPosition {
    try #require(CardPosition(rawValue: raw))
  }

  /// Whether the ReferenceFeature source `file` has `line` as a whole line,
  /// trimmed. A pin compares a Bool, so a failure reports its message, not
  /// the whole file.
  private static func has(_ line: String, in file: String) throws -> Bool {
    try lines(of: file).contains(line)
  }

  /// How many lines of the ReferenceFeature source `file` contain `text`.
  private static func count(_ text: String, in file: String) throws -> Int {
    try lines(of: file).count { $0.contains(text) }
  }

  /// The trimmed lines of a ReferenceFeature source file.
  private static func lines(of file: String) throws -> [String] {
    try Repository.sourceLines("Packages/ChronoTarotKit/Sources/ReferenceFeature/\(file)")
  }
}
