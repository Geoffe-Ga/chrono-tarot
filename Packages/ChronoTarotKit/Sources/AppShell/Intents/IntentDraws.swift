import DrawService
import Foundation
import Observation

/// The draws the App Intents make, through the draw service the interface
/// draws through (FR-SYS-1, docs/SPEC.md 2.3, docs/adr/0029).
///
/// The composition root builds the one instance, and the app registers it for
/// the intents as it starts. It holds no clock and no view model, so an
/// intent waits for the draw and the save and for nothing else.
@MainActor
@Observable
final class IntentDraws {
  // MARK: Lifecycle

  /// The draws made through `service`.
  init(service: any CardDrawing) {
    self.service = service
  }

  // MARK: Internal

  /// How many of these draws the journal has saved since launch. The root
  /// view reloads the Journal each time it rises, so an open Journal lists
  /// the card an intent drew behind it (docs/SPEC.md 6.1).
  private(set) var savedDraws = 0

  /// Draws a card and saves it, as a draw in the app does, and returns what
  /// to tell the wearer: the card, and whether it was saved, or that the
  /// deck could not be opened and nothing was drawn. Draw goes on showing
  /// what it showed.
  func draw() async -> LocalizedStringResource {
    do {
      let draw = try await service.draw()
      if draw.saved {
        savedDraws += 1
      }
      return IntentDrawAnswer.card(draw)
    } catch {
      return IntentDrawAnswer.deckFailed
    }
  }

  // MARK: Private

  private let service: any CardDrawing
}
