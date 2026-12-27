import AppIntents
import DrawFeature
import Journal
import Settings
import TarotCore
import Testing
import TestSupport
@testable import AppShell

/// A press of the draw control brings Draw on screen and draws one ordinary
/// card there, as a tap on the orb does (FR-SYS-5, docs/adr/0034).
///
/// `drawFromControl()` is the press, and `completeRequestedDraw()` is what Draw's
/// view runs once a draw is asked for, so no test here waits. What a press
/// leaves open is in ``DrawControlNoteTests``.
@MainActor
struct DrawControlTests {
  /// The orb's draw and the control's, from one seed with reversals on: the
  /// same cards, saved alike, with the same reveal and haptics.
  @Test(arguments: Area.allCases)
  func `from any page, the control draws on Draw exactly what the orb would`(page: Area) async throws {
    let settings = InMemorySettingsStore()
    await settings.set(.reversals, to: true)
    let tapped = InMemoryJournalStore()
    let pressed = InMemoryJournalStore()
    let orb = try WidgetRoot(journal: tapped, settings: settings).root
    let control = try WidgetRoot(journal: pressed, settings: settings).root
    for draws in 1 ... 6 {
      control.navigation.selectedArea = page
      orb.draw.requestDraw()
      control.drawFromControl()
      #expect(control.navigation.selectedArea == .draw)
      for root in [orb, control] {
        await root.draw.completeRequestedDraw()
      }
      #expect(control.draw.phase == orb.draw.phase, "the same reveal")
      #expect(control.draw.phase == (draws == 1 ? .morphing : .revealing))
      for root in [orb, control] {
        await root.draw.finishReveal()
      }
      #expect(control.draw.revealedCard == orb.draw.revealedCard)
      #expect(control.draw.drawFeedback == draws)
      #expect(control.draw.revealFeedback == draws)
      #expect(control.draw.savedDraws == draws)
    }
    let entries = await pressed.entries()
    #expect(entries.count == 6)
    #expect(await entries == tapped.entries())
    #expect(Set(entries.map(\.orientation)) == [.upright, .reversed])
  }

  @Test
  func `a press that launches the app waits for the deck, then draws once`() async throws {
    let journal = SteeredJournalStore()
    let root = try WidgetRoot(journal: journal).root
    #expect(root.draw.deckStatus == .loading)
    root.drawFromControl()
    #expect(root.draw.isDrawing, "Draw's view completes it as it appears")
    #expect(await journal.saves == 0)
    await root.draw.completeRequestedDraw()
    await root.draw.loadDeck()
    #expect(root.draw.revealedCard != nil)
    #expect(await journal.saves == 1)
  }

  /// The deck fails its first read and opens on the next, so a request kept
  /// for later would draw then.
  @Test
  func `a press whose deck cannot be read shows the failed deck, and draws nothing later`() async throws {
    let journal = SteeredJournalStore()
    let decks = try FailFirstReadDeckSource(wrapping: FixtureDeckSource.fixtures("fixture-deck"))
    let root = try WidgetRoot(journal: journal, decks: decks).root
    root.drawFromControl()
    await root.draw.completeRequestedDraw()
    #expect(root.navigation.selectedArea == .draw)
    #expect(root.draw.deckStatus == .failed)

    root.navigation.selectedArea = .journal
    root.drawFromControl()
    #expect(root.navigation.selectedArea == .draw, "a deck that has failed already shows too")
    #expect(!root.draw.isDrawing)
    root.draw.requestRetry()
    await root.draw.loadDeck()
    await root.draw.completeRequestedDraw()
    #expect(root.draw.canDraw)
    #expect(root.draw.phase == .idle)
    #expect(await journal.saves == 0)
  }

  /// Asked for and not yet drawn, then on its way: both are one draw to the
  /// wearer. Once the card lies face up, a press draws again.
  @Test
  func `two quick presses draw one card, and one after it lands draws another`() async throws {
    let journal = SteeredJournalStore()
    let root = try WidgetRoot(journal: journal).root
    root.drawFromControl()
    root.drawFromControl()
    await root.draw.completeRequestedDraw()
    #expect(root.draw.phase == .morphing)
    root.drawFromControl()
    await root.draw.completeRequestedDraw()
    #expect(await journal.saves == 1)
    await root.draw.finishReveal()
    root.drawFromControl()
    await root.draw.completeRequestedDraw()
    #expect(await journal.saves == 2)
  }

  @Test
  func `a draw the wearer started is the only one, and comes on screen`() async throws {
    let journal = SteeredJournalStore()
    let root = try WidgetRoot(journal: journal).root
    root.draw.requestDraw()
    root.navigation.selectedArea = .reference
    root.drawFromControl()
    await root.draw.completeRequestedDraw()
    #expect(root.navigation.selectedArea == .draw)
    #expect(await journal.saves == 1)
  }

  @Test(arguments: [true, false])
  func `a sheet over Draw is put away at once, and a new card drawn`(isDetail: Bool) async throws {
    let journal = SteeredJournalStore()
    let root = try WidgetRoot(journal: journal).root
    await root.draw.draw()
    await root.draw.finishReveal()
    if isDetail {
      root.draw.showInfo()
    } else {
      root.draw.returnToDrawControl()
      root.draw.showSettings()
    }
    #expect(root.draw.destination != nil)
    root.drawFromControl()
    #expect(root.draw.destination == nil)
    await root.draw.completeRequestedDraw()
    #expect(root.draw.revealedEntryID == SequentialIDs.id(2))
    #expect(await journal.saves == 2)
  }

  /// Everything the root view runs again: the scene's phase, the page, a
  /// widget's link, Draw's own tasks, and then a new launch over the same
  /// journal.
  @Test
  func `a press is answered once, whatever happens after it`() async throws {
    let journal = SteeredJournalStore()
    let root = try WidgetRoot(journal: journal).root
    root.drawFromControl()
    await root.draw.completeRequestedDraw()
    await root.draw.finishReveal()
    for page in [Area.journal, .reference, .draw] {
      root.navigation.selectedArea = page
      await root.pageChanged()
      await root.activityChanged(isActive: false)
      await root.activityChanged(isActive: true)
      await root.followLink()
      await root.draw.loadDeck()
      await root.draw.completeRequestedDraw()
    }
    #expect(await journal.saves == 1)

    let relaunched = try WidgetRoot(journal: journal).root
    await relaunched.pageChanged()
    await relaunched.activityChanged(isActive: true)
    await relaunched.draw.loadDeck()
    await relaunched.draw.completeRequestedDraw()
    #expect(relaunched.draw.phase == .idle)
    #expect(await journal.saves == 1)
  }

  /// FR-DAY-3: today still has no card, and the widget has nothing new.
  @Test
  func `the control's card is an ordinary one, and today's card is untouched`() async throws {
    let journal = SteeredJournalStore()
    let app = try WidgetRoot(journal: journal)
    await app.root.draw.refreshCardOfTheDay()
    app.root.drawFromControl()
    await app.root.draw.completeRequestedDraw()
    #expect(await journal.entries().map(\.kind) == [.ordinary])
    #expect(app.root.draw.dailyStatus == .invitation)
    await app.root.draw.refreshCardOfTheDay()
    #expect(app.root.draw.dailyStatus == .invitation)
    #expect(app.reloads == 0)
  }

  /// Run by App Intents' own perform flow, the press reaches the root that
  /// was registered, and asks before it returns.
  @Test
  func `a press the system runs asks the registered root`() async throws {
    let root = try WidgetRoot(journal: InMemoryJournalStore()).root
    root.navigation.selectedArea = .reference
    let manager = AppDependencyManager()
    root.registerIntents(with: manager)
    #expect(try await RegisteredControlIntent(manager: manager)(donate: false))
    #expect(root.navigation.selectedArea == .draw)
    #expect(root.draw.isDrawing)
  }
}
