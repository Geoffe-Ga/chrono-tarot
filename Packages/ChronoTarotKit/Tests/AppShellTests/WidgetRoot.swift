import DeckLibrary
import DeckStore
import DrawFeature
import Foundation
import Journal
import Settings
import TestSupport
@testable import AppShell

/// A composition root for the widget's and the control's tests, at noon GMT on
/// 24 December 2026, and how many times it has asked for the widget to be
/// reloaded.
@MainActor
struct WidgetRoot {
  // MARK: Lifecycle

  init(
    journal: any JournalStore,
    decks: (any DeckSource)? = nil,
    settings: InMemorySettingsStore = InMemorySettingsStore(),
    dayChanges: @escaping CompositionRoot.FollowDays = { _ in
      // The day never turns.
    },
  ) throws {
    let counted = ReloadCounter()
    self.counter = counted
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = .gmt
    self.root = try CompositionRoot(
      generator: SeededGenerator(seed: 7),
      deckSource: decks ?? FixtureDeckSource.fixtures("fixture-deck"),
      entitlements: FreeDeckEntitlementProvider(),
      journal: journal,
      settings: settings,
      clock: ImmediateClock(),
      turnClock: ImmediateClock(),
      makeID: SequentialIDs().next,
      timeZone: { .gmt },
      now: { Self.noon },
      calendar: calendar,
      dayChanges: dayChanges,
      reloadWidgets: counted.reload,
    )
  }

  // MARK: Internal

  nonisolated static let noon = Date(timeIntervalSince1970: 1_798_113_600)

  let root: CompositionRoot

  /// How many reloads have been asked for.
  var reloads: Int {
    counter.count
  }

  /// Draws today's card as the wearer does, by a tap on the invitation.
  func drawCardOfTheDay() async {
    await root.draw.refreshCardOfTheDay()
    root.draw.requestCardOfTheDay()
    await root.draw.completeRequestedDraw()
  }

  // MARK: Private

  private let counter: ReloadCounter
}
