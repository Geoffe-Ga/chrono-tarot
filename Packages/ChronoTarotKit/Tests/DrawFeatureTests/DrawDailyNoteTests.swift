import Journal
import Testing
import TestSupport
@testable import DrawFeature

/// The note of a card of the day put away and shown again (docs/SPEC.md
/// 7.5): the card is read from the journal each time, and that read may
/// answer with the note as it was before a save that landed meanwhile (re:
/// #233).
@MainActor
@Suite(.timeLimit(.minutes(1)))
struct DrawDailyNoteTests {
  @Test(arguments: ["Saved late.", nil])
  func `today's card shown again keeps a note saved while it was read`(note: String?) async throws {
    let journal = InMemoryJournalStore()
    let service = try LateDailyService(
      wrapping: DrawModels.service(over: FixtureDeckSource.fixtures("fixture-deck"), journal: journal),
    )
    let model = DrawModels.serving(service)
    try await DrawModels.drawDaily(by: model)
    let entryID = try #require(model.revealedEntryID)
    model.showInfo()
    model.editNote()
    let editor = try #require(model.noteEditor)
    let first = try await journal.setNote("First.", forEntry: entryID)
    model.noteRead(first.note, forEntry: entryID)
    model.returnToDrawControl()
    await service.holdNextAnswer()
    model.requestCardOfTheDay()
    try await withThrowingTaskGroup(of: Void.self) { group in
      group.addTask { await model.completeRequestedDraw() }
      try await waitUntil("the service holds the call") { await service.isHeld }
      model.noteSaved(note, from: editor)
      await service.release()
    }
    #expect(model.revealedEntryID == entryID)
    #expect(model.revealedNote == note)

    // The next time it is shown, the journal knows better again.
    _ = try await journal.setNote("Edited in the Journal.", forEntry: entryID)
    model.returnToDrawControl()
    model.requestCardOfTheDay()
    await model.completeRequestedDraw()
    #expect(model.revealedNote == "Edited in the Journal.")
  }
}
