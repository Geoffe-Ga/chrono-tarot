import DrawFeature
public import Foundation
import Journal
import JournalFeature
import os
import Widgets

/// Where a tap on the card-of-the-day widget leads (FR-SYS-4,
/// docs/adr/0033). It only ever shows: a link draws nothing (FR-DAY-3).
public extension CompositionRoot {
  /// Takes the link a widget handed the app, which the root view then
  /// follows with ``followLink()``. A URL no widget of ours writes is
  /// ignored, and the app stays where it is.
  func open(_ url: URL) {
    guard let link = CardOfTheDayLink(url) else {
      Self.linkLogger.error("The app was handed a link it does not know: \(url)")
      return
    }

    navigation.open(link)
  }

  /// Follows the last link taken, once.
  ///
  /// - A card opens as its entry in the Journal, which has its art, meaning,
  ///   stamp and note, whether or not its day has ended since the widget was
  ///   drawn.
  /// - With no card, or a card deleted since, Draw shows its draw control and
  ///   what the journal says of today: as a rule, the invitation.
  /// - If the journal cannot be read, Draw says so (FR-JRN-9).
  ///
  /// Whatever is presented over the page is put away, except a note being
  /// written: its draft would be lost, so the link is dropped instead.
  func followLink() async {
    guard let link = navigation.takeLink(), draw.noteEditor == nil, journal.noteEditor == nil else {
      return
    }

    switch link {
    case .draw:
      showDrawControl()
      await draw.refreshCardOfTheDay()

    case let .card(id):
      await showCard(id)
    }
  }

  // MARK: Private

  private static let linkLogger = Logger(subsystem: "com.creekmasons.ChronoTarot", category: "AppShell")

  /// Opens the entry `id` in the Journal, or Draw if there is none.
  private func showCard(_ id: UUID) async {
    do {
      guard let entry = try await journalStore.holding([id]).first else {
        showDrawControl()
        await draw.refreshCardOfTheDay()
        return
      }

      draw.dismissDetail()
      journal.cancel()
      journal.open(entry)
      navigation.selectedArea = .journal
    } catch {
      showDrawControl()
      draw.noteDailyUnreadable()
    }
  }

  private func showDrawControl() {
    navigation.selectedArea = .draw
    draw.showDrawControl()
  }
}
