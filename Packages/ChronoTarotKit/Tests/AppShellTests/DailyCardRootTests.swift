import DeckStore
import DrawFeature
import Foundation
import Journal
import JournalFeature
import Settings
import Testing
import TestSupport
@testable import AppShell

/// Nothing is ever drawn without the wearer asking (FR-DAY-3): the app's
/// root asks the journal about today's card at launch, on a change of page
/// and when the day may have turned, and only ever reads.
@MainActor
struct DailyCardRootTests {
  // MARK: Internal

  @Test
  func `launch and every change of page ask whether today has a card, and draw nothing`() async throws {
    let journal = SteeredJournalStore()
    let root = try Self.root(journal: journal)
    #expect(root.draw.dailyStatus == .unknown)
    for area in [Area.draw, .journal, .reference, .draw] {
      root.navigation.selectedArea = area
      await root.pageChanged()
      await root.reloadJournal()
      await root.draw.completeRequestedDraw()
    }
    #expect(root.draw.dailyStatus == .invitation)
    #expect(root.draw.revealedCard == nil)
    #expect(root.draw.phase == .idle)
    #expect(await journal.saves == 0)
  }

  /// The wearer draws today's card, deletes it in the Journal and comes back.
  @Test
  func `today's card deleted in the Journal is invited again on coming back to Draw`() async throws {
    let journal = SteeredJournalStore()
    let root = try Self.root(journal: journal)
    await root.pageChanged()
    root.draw.requestCardOfTheDay()
    await root.draw.completeRequestedDraw()
    #expect(root.draw.dailyStatus != .invitation)
    let id = try #require(root.draw.revealedEntryID)
    root.navigation.selectedArea = .journal
    await root.pageChanged()
    await journal.delete([id])
    root.navigation.selectedArea = .draw
    await root.pageChanged()
    #expect(root.draw.dailyStatus == .invitation)
    #expect(await journal.saves == 1)
  }

  /// Today's card can be put away and shown again while a note saved from it
  /// is still on its way. The editor opened on it since stays open (re:
  /// #235), and the note shows on the card and in the Journal.
  @Test
  func `a late note on today's card leaves the editor opened since on it open`() async throws {
    let root = try Self.root(journal: SteeredJournalStore())
    await root.pageChanged()
    root.draw.requestCardOfTheDay()
    await root.draw.completeRequestedDraw()
    await root.draw.finishReveal()
    root.draw.showInfo()
    root.draw.editNote()
    let first = try #require(root.draw.noteEditor)
    let editor = root.noteEditor(for: first) { root.draw.noteSaved($0, from: first) }
    editor.draft = "Saved late."
    editor.requestSave()
    root.draw.returnToDrawControl()
    root.draw.requestCardOfTheDay()
    await root.draw.completeRequestedDraw()
    root.draw.showInfo()
    root.draw.editNote()
    let second = try #require(root.draw.noteEditor)
    #expect(second.entryID == first.entryID, "the same card, not another draw")
    await editor.completeRequest()
    #expect(root.draw.noteEditor == second)
    #expect(root.draw.revealedNote == "Saved late.")
    #expect(root.draw.savedNotes == 1)
    await root.reloadJournal()
    #expect(root.journal.entries.map(\.note) == ["Saved late."])
  }

  /// Midnight passes with Draw on screen: the invitation is back, and no
  /// card was drawn for the new day.
  @Test
  func `when the day turns the invitation comes back, and nothing is drawn`() async throws {
    let journal = SteeredJournalStore()
    let now = SettableNow(Self.start)
    let tomorrow = Self.start.addingTimeInterval(86400)
    let root = try Self.root(journal: journal, now: now) { changed in
      now.move(to: tomorrow)
      await changed()
    }
    await root.pageChanged()
    root.draw.requestCardOfTheDay()
    await root.draw.completeRequestedDraw()
    root.draw.returnToDrawControl()
    #expect(root.draw.dailyStatus != .invitation)
    await root.followDays()
    #expect(root.draw.dailyStatus == .invitation)
    #expect(root.draw.phase == .idle)
    #expect(await journal.saves == 1)
  }

  /// The day turned while the app was suspended and no notification came.
  @Test
  func `coming back to the front on a new day brings the invitation back, and draws nothing`() async throws {
    let journal = SteeredJournalStore()
    let now = SettableNow(Self.start)
    let root = try Self.root(journal: journal, now: now)
    await root.activityChanged(isActive: true)
    root.draw.requestCardOfTheDay()
    await root.draw.completeRequestedDraw()
    root.draw.returnToDrawControl()
    now.move(to: Self.start.addingTimeInterval(86400))
    await root.activityChanged(isActive: false)
    #expect(root.draw.dailyStatus != .invitation, "leaving the front asks nothing")
    await root.activityChanged(isActive: true)
    #expect(root.draw.dailyStatus == .invitation)
    #expect(root.draw.phase == .idle)
    #expect(await journal.saves == 1)
  }

  /// FR-DAY-4: the intent's draw is an ordinary one, so today still has no
  /// card.
  @Test
  func `a card drawn by the intent is not today's card`() async throws {
    let journal = SteeredJournalStore()
    let root = try Self.root(journal: journal)
    _ = await root.intents.draw()
    await root.pageChanged()
    #expect(await journal.entries().map(\.kind) == [.ordinary])
    #expect(root.draw.dailyStatus == .invitation)
  }

  /// SwiftUI does not run a task in these tests, so the wiring is read.
  @Test
  func `the root view follows the days, and the live app follows the system's`() throws {
    let view = try Repository.sourceLines("Packages/ChronoTarotKit/Sources/AppShell/RootView.swift")
    #expect(view.contains(".task { await root.followDays() }"))
    let active = ".task(id: scenePhase) { await root.activityChanged(isActive: scenePhase == .active) }"
    #expect(view.contains(active))
    let live = try Repository.sourceLines("Packages/ChronoTarotKit/Sources/AppShell/Live/CompositionRoot+Live.swift")
    #expect(live.contains("dayChanges: { await DayChanges.follow(on: .default, $0) },"))
  }

  /// Each of the system's notifications calls back, and nothing more does
  /// once the task is cancelled.
  @Test(.timeLimit(.minutes(1)), arguments: DayChanges.names)
  func `a new day, a new zone and a clock set each call back until the task is cancelled`(
    name: Notification.Name,
  ) async {
    let center = NotificationCenter()
    let (calls, call) = AsyncStream.makeStream(of: Void.self)
    await withTaskGroup { group in
      group.addTask {
        await DayChanges.follow(on: center) { call.yield() }
        call.finish()
      }
      // Posted until heard: following starts at a moment the test cannot
      // see, and a notification posted before it is not kept.
      group.addTask {
        while !Task.isCancelled {
          center.post(name: name, object: nil)
          await Task.yield()
        }
      }
      var heard = calls.makeAsyncIterator()
      #expect(await heard.next() != nil)
      group.cancelAll()
      while await heard.next() != nil {
        // Drains what was heard before the cancel; the stream then ends.
      }
    }
  }

  @Test
  func `the days followed are midnight, a new zone and a clock set`() {
    #expect(DayChanges.names == [.NSCalendarDayChanged, .NSSystemTimeZoneDidChange, .NSSystemClockDidChange])
  }

  // MARK: Private

  private static let start = Date(timeIntervalSince1970: 1_800_000_000)

  private static func root(
    journal: any JournalStore,
    now: SettableNow = SettableNow(start),
    dayChanges: @escaping CompositionRoot.FollowDays = { _ in
      // The day never turns.
    },
  ) throws -> CompositionRoot {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = .gmt
    return try CompositionRoot(
      generator: SeededGenerator(seed: 7),
      deckSource: FixtureDeckSource.fixtures("fixture-deck"),
      entitlements: FreeDeckEntitlementProvider(),
      journal: journal,
      settings: InMemorySettingsStore(),
      clock: ImmediateClock(),
      turnClock: ImmediateClock(),
      makeID: SequentialIDs().next,
      timeZone: { .gmt },
      now: now.date,
      calendar: calendar,
      dayChanges: dayChanges,
    )
  }
}
