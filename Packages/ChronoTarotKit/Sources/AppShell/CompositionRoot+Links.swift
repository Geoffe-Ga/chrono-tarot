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
    guard let link = navigation.takeLink(), !isWritingNote else {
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

  /// Opens the entry `id` in the Journal, or Draw if there is none. The
  /// wearer may have started a note while the journal was being read, so it
  /// looks again before it puts anything away. A read whose task was
  /// cancelled, as the next link does, changes nothing: that link was tapped
  /// later, and may have been followed already. Nor does a read overtaken by a
  /// press of the draw control, which cancels no task (docs/adr/0034).
  private func showCard(_ id: UUID) async {
    let overtakenBefore = navigation.linksOvertaken
    let found = await entry(id)
    guard !Task.isCancelled, navigation.linksOvertaken == overtakenBefore, !isWritingNote else {
      return
    }

    switch found {
    case let .success(saved?):
      draw.dismissDetail()
      journal.cancel()
      journal.open(saved)
      navigation.selectedArea = .journal

    case .success(nil):
      showDrawControl()
      await draw.refreshCardOfTheDay()

    case .failure:
      showDrawControl()
      draw.noteDailyUnreadable()
    }
  }

  /// The entry `id` as the journal holds it, `nil` if it holds none, or why
  /// it could not be read. A note saved while it was being read, on Draw or
  /// in the Journal, may be missing from the answer, and an entry deleted
  /// meanwhile may still be in it, so it is then read again (re: #240, #242).
  private func entry(_ id: UUID) async -> Result<JournalEntry?, JournalError> {
    while true {
      let savesBefore = noteSaves
      let deletesBefore = draw.journalDeletes
      let found: Result<JournalEntry?, JournalError>
      do {
        found = try await .success(journalStore.holding([id]).first)
      } catch {
        found = .failure(error)
      }
      if noteSaves == savesBefore, draw.journalDeletes == deletesBefore {
        return found
      }
    }
  }

  private func showDrawControl() {
    navigation.selectedArea = .draw
    draw.showDrawControl()
  }
}

extension CompositionRoot {
  /// Whether a note is being written, over Draw's card or in the Journal.
  var isWritingNote: Bool {
    draw.noteEditor != nil || journal.noteEditor != nil
  }
}
