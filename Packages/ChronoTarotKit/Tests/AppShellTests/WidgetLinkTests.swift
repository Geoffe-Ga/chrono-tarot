import DrawFeature
import Foundation
import Journal
import JournalFeature
import Testing
import TestSupport
import Widgets
@testable import AppShell

/// A tap on the card-of-the-day widget opens that card, or Draw when there is
/// none, and never draws (FR-SYS-4, FR-DAY-3, docs/adr/0033).
@MainActor
struct WidgetLinkTests {
  // MARK: Internal

  /// From any page, and whichever card Draw had on show.
  @Test(arguments: Area.allCases)
  func `a card's link opens its entry in the Journal`(page: Area) async throws {
    let journal = SteeredJournalStore(holding: [Self.today])
    let app = try WidgetRoot(journal: journal)
    app.root.navigation.selectedArea = page
    app.root.draw.showSettings()
    try await Self.follow(.card(Self.today.id), in: app.root)
    #expect(app.root.navigation.selectedArea == .journal)
    #expect(app.root.journal.path == [.entry(Self.today.id)])
    #expect(app.root.draw.destination == nil, "nothing covers the card")
    await app.root.reloadJournal()
    #expect(app.root.journal.path == [.entry(Self.today.id)], "it stays open once the Journal has loaded")
    #expect(await journal.saves == 0)
  }

  /// The widget may be tapped a moment after midnight, before it changes.
  @Test
  func `the card shown opens even when its day has ended`() async throws {
    let yesterday = Self.card(1, hoursAgo: 24)
    let app = try WidgetRoot(journal: SteeredJournalStore(holding: [yesterday, Self.card(2, hoursAgo: 1)]))
    try await Self.follow(.card(yesterday.id), in: app.root)
    #expect(app.root.journal.path == [.entry(yesterday.id)])
  }

  @Test
  func `a card deleted since opens Draw with the invitation, and draws nothing`() async throws {
    let journal = SteeredJournalStore()
    let app = try WidgetRoot(journal: journal)
    app.root.navigation.selectedArea = .reference
    try await Self.follow(.card(Self.today.id), in: app.root)
    Self.expectInvitation(app.root)
    #expect(app.root.journal.path.isEmpty)
    #expect(await journal.saves == 0)
  }

  /// With an ordinary card on show, whose sheet is open: both are put away,
  /// so the invitation is on screen, and the hint about swiping stays.
  @Test
  func `a tap on the invitation opens Draw's invitation, and draws nothing`() async throws {
    let journal = SteeredJournalStore()
    let app = try WidgetRoot(journal: journal)
    await app.root.draw.draw()
    await app.root.draw.finishReveal()
    app.root.draw.showInfo()
    app.root.navigation.selectedArea = .journal
    try await Self.follow(.draw, in: app.root)
    await app.root.draw.completeRequestedDraw()
    Self.expectInvitation(app.root)
    #expect(app.root.draw.destination == nil)
    #expect(!app.root.draw.isSwipeHintRetired)
    #expect(await journal.saves == 1, "only the draw before the tap")
  }

  @Test
  func `a journal that cannot be read opens Draw, which says so`() async throws {
    let app = try WidgetRoot(journal: FailingJournalStore())
    app.root.navigation.selectedArea = .reference
    try await Self.follow(.card(Self.today.id), in: app.root)
    #expect(app.root.navigation.selectedArea == .draw)
    #expect(app.root.draw.showsDailyUnreadable)
    #expect(app.root.draw.dailyStatus == .unknown)
    #expect(app.root.draw.phase == .idle)
  }

  @Test(arguments: [
    "chronotarot://card-of-the-day/not-an-id",
    "chronotarot://card-of-the-day/00000000-0000-0000-0000-000000000001/draw",
    "chronotarot://draw",
    "https://example.com/card-of-the-day",
  ])
  func `a malformed link changes nothing`(text: String) async throws {
    let app = try WidgetRoot(journal: SteeredJournalStore(holding: [Self.today]))
    app.root.navigation.selectedArea = .reference
    try app.root.open(#require(URL(string: text)))
    #expect(app.root.navigation.linksOpened == 0)
    await app.root.followLink()
    #expect(app.root.navigation.selectedArea == .reference)
    #expect(app.root.journal.path.isEmpty)
  }

  /// A draft lives only in its editor, so a link never closes one.
  @Test
  func `a note being written stays open, and the link is dropped`() async throws {
    let app = try WidgetRoot(journal: SteeredJournalStore(holding: [Self.today]))
    app.root.navigation.selectedArea = .journal
    await app.root.reloadJournal()
    app.root.journal.open(Self.today)
    app.root.journal.editNote(Self.today.id)
    let editor = try #require(app.root.journal.noteEditor)
    try await Self.follow(.draw, in: app.root)
    #expect(app.root.navigation.selectedArea == .journal)
    #expect(app.root.journal.noteEditor === editor)
    app.root.journal.noteEditor = nil
    await app.root.followLink()
    #expect(app.root.navigation.selectedArea == .journal, "it is not followed late")
  }

  @Test
  func `a note being written over Draw's card stays open too`() async throws {
    let app = try WidgetRoot(journal: SteeredJournalStore(holding: [Self.today]))
    await app.root.draw.draw()
    await app.root.draw.finishReveal()
    app.root.draw.showInfo()
    app.root.draw.editNote()
    #expect(app.root.draw.noteEditor != nil)
    try await Self.follow(.card(Self.today.id), in: app.root)
    #expect(app.root.navigation.selectedArea == .draw)
    #expect(app.root.draw.noteEditor != nil)
  }

  /// The wearer may start a note while the journal is still being read for
  /// the card, whether or not it turns out to hold it.
  @Test(.timeLimit(.minutes(1)), arguments: [true, false])
  func `a note started while the card is looked up stays open`(isHeld: Bool) async throws {
    let journal = ScriptedJournalStore()
    try await journal.append(Self.today)
    let app = try WidgetRoot(journal: journal)
    app.root.navigation.selectedArea = .draw
    await app.root.draw.draw()
    await app.root.draw.finishReveal()
    app.root.draw.showInfo()
    try app.root.open(#require(CardOfTheDayLink.card(isHeld ? Self.today.id : SequentialIDs.id(99)).url))
    await journal.holdNextHolding()
    async let following: Void = app.root.followLink()
    while await !journal.isHoldingHeld, !Task.isCancelled {
      await Task.yield()
    }
    app.root.draw.editNote()
    let editor = app.root.draw.noteEditor
    // Released before anything may throw, so a failure never leaves it held.
    await journal.releaseHolding()
    await following
    #expect(editor != nil)
    #expect(app.root.draw.noteEditor == editor)
    #expect(app.root.draw.phase == .revealed)
    #expect(app.root.navigation.selectedArea == .draw)
    #expect(app.root.journal.path.isEmpty)
  }

  /// The same link tapped twice changes the key the root view's task is run
  /// on twice, and a link is followed once.
  @Test
  func `each tap is followed once`() async throws {
    let app = try WidgetRoot(journal: SteeredJournalStore(holding: [Self.today]))
    try await Self.follow(.card(Self.today.id), in: app.root)
    app.root.navigation.selectedArea = .draw
    await app.root.followLink()
    #expect(app.root.navigation.selectedArea == .draw)
    try await Self.follow(.card(Self.today.id), in: app.root)
    #expect(app.root.navigation.selectedArea == .journal)
    #expect(app.root.navigation.linksOpened == 2)
    #expect(app.root.journal.path == [.entry(Self.today.id)], "its page is not pushed twice")
  }

  /// SwiftUI hands over no URL in these tests, so the wiring is read.
  @Test
  func `the root view takes each link and follows it in a task`() throws {
    let view = try Repository.sourceLines("Packages/ChronoTarotKit/Sources/AppShell/RootView.swift")
    #expect(view.contains(".onOpenURL { root.open($0) }"))
    #expect(view.contains(".task(id: navigation.linksOpened) { await root.followLink() }"))
  }

  // MARK: Private

  private static let today = card(1, hoursAgo: 1)

  private static func card(_ number: UInt8, hoursAgo hours: Double) -> JournalEntry {
    .fixture(
      id: UUID(uuid: (0xCA, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, number)),
      drawnAt: WidgetRoot.noon.addingTimeInterval(-hours * 3600),
      kind: .daily,
    )
  }

  /// Hands `link` to the app as a URL, as WidgetKit does, and follows it.
  private static func follow(_ link: CardOfTheDayLink, in root: CompositionRoot) async throws {
    try root.open(#require(link.url))
    await root.followLink()
  }

  /// Draw is on screen at its draw control, inviting.
  private static func expectInvitation(_ root: CompositionRoot) {
    #expect(root.navigation.selectedArea == .draw)
    #expect(root.draw.dailyStatus == .invitation)
    #expect(root.draw.phase == .idle)
  }
}
