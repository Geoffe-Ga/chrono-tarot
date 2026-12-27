import DrawFeature
import Foundation
import Journal
import JournalFeature
import Testing
import TestSupport
import Widgets
@testable import AppShell

/// A press of the draw control and a tap on the card-of-the-day widget that
/// cross: the later one wins (FR-SYS-4, FR-SYS-5, docs/adr/0034).
@Suite(.timeLimit(.minutes(1)))
@MainActor
struct DrawControlLinkTests {
  // MARK: Internal

  /// The link's read of the journal is held until the press's card lies face
  /// up, so each answer would change the screen in its own way.
  @Test(arguments: WidgetLinkOvertakenTests.LateAnswer.allCases)
  func `a press overtakes a link whose card is being read`(late: WidgetLinkOvertakenTests.LateAnswer) async throws {
    let journal = ScriptedJournalStore()
    try await journal.append(Self.today)
    let root = try WidgetRoot(journal: journal).root
    root.navigation.selectedArea = .reference
    try root.open(Self.url(of: late == .noCard ? SequentialIDs.id(99) : Self.today.id))
    await journal.holdNextHolding(failing: late == .failure)
    async let following: Void = root.followLink()
    try await waitUntil("the journal holds the check") { await journal.isHoldingHeld }
    root.drawFromControl()
    await root.draw.completeRequestedDraw()
    await root.draw.finishReveal()
    await journal.releaseHolding()
    await following
    #expect(root.navigation.selectedArea == .draw, "the press came later")
    #expect(root.draw.phase == .revealed, "the card it drew stays on show")
    #expect(root.journal.path.isEmpty)
    #expect(!root.draw.showsDailyUnreadable)
  }

  /// The widget's card is being deleted in the Journal, so the link reads it
  /// again, and Draw asks about today again (re: #242). Neither disturbs the
  /// card the press drew.
  @Test
  func `a press overtakes a link read again after a delete, and its card stays on show`() async throws {
    let journal = ScriptedJournalStore()
    try await journal.append(Self.today)
    let root = try WidgetRoot(journal: journal).root
    root.navigation.selectedArea = .journal
    await root.reloadJournal()
    try root.open(Self.url(of: Self.today.id))
    await journal.holdNextHolding()
    async let following: Void = root.followLink()
    try await waitUntil("the journal holds the check") { await journal.isHoldingHeld }
    root.journal.delete(Self.today)
    root.drawFromControl()
    await root.draw.completeRequestedDraw()
    await root.draw.finishReveal()
    let drawn = root.draw.revealedEntryID
    await root.journal.completeWrite()
    await root.pageChanged()
    await journal.releaseHolding()
    await following
    #expect(root.draw.journalDeletes == 1)
    #expect(root.navigation.selectedArea == .draw)
    #expect(root.draw.phase == .revealed)
    #expect(root.draw.dailyStatus == .invitation, "today's card is gone")
    #expect(await journal.entries().map(\.id) == [drawn], "the delete goes on, and one card was drawn")
  }

  @Test
  func `a press drops a link not yet taken, and the next link is followed`() async throws {
    let journal = SteeredJournalStore(holding: [Self.today])
    let root = try WidgetRoot(journal: journal).root
    let link = try Self.url(of: Self.today.id)
    root.open(link)
    root.drawFromControl()
    await root.followLink()
    #expect(root.navigation.selectedArea == .draw)
    #expect(root.journal.path.isEmpty)
    #expect(root.draw.isDrawing)
    root.open(link)
    await root.followLink()
    #expect(root.journal.path == [.entry(Self.today.id)])
  }

  /// The note is closed before the link is followed, or its read answers, so
  /// only the dropped press could stop it.
  @Test(arguments: [true, false])
  func `a press dropped for a note leaves the link alone`(isBeingRead: Bool) async throws {
    let journal = ScriptedJournalStore()
    try await journal.append(Self.today)
    let root = try WidgetRoot(journal: journal).root
    await root.draw.draw()
    await root.draw.finishReveal()
    root.draw.showInfo()
    try root.open(Self.url(of: Self.today.id))
    if isBeingRead {
      await journal.holdNextHolding()
      async let following: Void = root.followLink()
      try await waitUntil("the journal holds the check") { await journal.isHoldingHeld }
      Self.pressDuringNote(root)
      await journal.releaseHolding()
      await following
    } else {
      Self.pressDuringNote(root)
      await root.followLink()
    }
    #expect(root.navigation.selectedArea == .journal)
    #expect(root.journal.path == [.entry(Self.today.id)])
    #expect(!root.draw.isDrawing)
  }

  /// As for any link during a draw: the link says what is on screen, and the
  /// draw goes on behind it, so its card is saved and waits on Draw.
  @Test
  func `a link tapped after a press opens its card, and the draw still finishes`() async throws {
    let journal = SteeredJournalStore(holding: [Self.today])
    let root = try WidgetRoot(journal: journal).root
    root.drawFromControl()
    try root.open(Self.url(of: Self.today.id))
    await root.followLink()
    await root.draw.completeRequestedDraw()
    await root.draw.finishReveal()
    #expect(root.navigation.selectedArea == .journal)
    #expect(root.journal.path == [.entry(Self.today.id)])
    #expect(root.draw.phase == .revealed)
    #expect(await journal.saves == 1)
  }

  // MARK: Private

  private static let today = JournalEntry.fixture(
    id: SequentialIDs.id(77),
    drawnAt: WidgetRoot.noon.addingTimeInterval(-3600),
    kind: .daily,
  )

  /// Presses the control while a note is open over Draw's card, then closes
  /// the note.
  private static func pressDuringNote(_ root: CompositionRoot) {
    root.draw.editNote()
    #expect(root.draw.noteEditor != nil)
    root.drawFromControl()
    root.draw.noteEditor = nil
  }

  /// The URL a widget showing the entry `id` carries.
  private static func url(of id: UUID) throws -> URL {
    try #require(CardOfTheDayLink.card(id).url)
  }
}
