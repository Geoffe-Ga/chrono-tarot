import Foundation
import SwiftUI
import TarotCore

/// Every line of text the Draw area shows or announces, by its key in
/// DrawFeature's own String Catalog, `Localizable.xcstrings` (NFR-7,
/// docs/adr/0019).
///
/// The view and its announcements read their words only through this type,
/// so a test can check that each line is in the catalog and that the
/// catalog holds nothing else.
enum DrawCopy: String, CaseIterable {
  /// VoiceOver's label for the orb that draws a card.
  case drawButton = "draw.button"

  /// Beside a card that could not be saved (FR-DRAW-4).
  case notSaved = "draw.notSaved"

  /// What VoiceOver says when a card could not be saved.
  case notSavedAnnouncement = "draw.notSaved.announcement"

  /// The heading of the screen shown when the deck cannot be loaded (FR-DRAW-8).
  case deckFailedTitle = "draw.deckFailed.title"

  /// The explanation under that heading.
  case deckFailedMessage = "draw.deckFailed.message"

  /// The Retry button's title.
  case retryButton = "draw.retry"

  /// The Retry button's title while a Retry is running.
  case retryingButton = "draw.retrying"

  /// What VoiceOver adds to say what Retry does.
  case retryHint = "draw.retry.hint"

  /// What VoiceOver says when a Retry fails.
  case retryFailedAnnouncement = "draw.retryFailed.announcement"

  /// VoiceOver's label for the drawn card: a format whose placeholders take
  /// its name, orientation and deck (`CardDetail.accessibilityLabel`, A11Y-1).
  case cardLabel = "draw.card.label"

  /// VoiceOver's hint on the card while it turns over: a tap skips (UX-1).
  case cardHintSkip = "draw.card.hint.skip"

  /// VoiceOver's hint on the revealed card: a tap opens its detail.
  case cardHintDetail = "draw.card.hint.detail"

  /// The VoiceOver action that puts the revealed card away.
  case backToDraw = "draw.card.backToDraw"

  /// The hint over a card left lying: scrolling puts it away.
  case scrollHint = "draw.scrollHint"

  /// VoiceOver's label for the info button that opens card detail.
  case infoButton = "draw.info"

  /// Card detail: the card lies the way it is printed.
  case upright = "draw.orientation.upright"

  /// Card detail, and the label over a reversed card on Draw: the card lies
  /// upside down (A11Y-4).
  case reversed = "draw.orientation.reversed"

  /// The button that closes card detail.
  case detailDone = "draw.detail.done"

  /// VoiceOver's label for the card's art in detail, a button that shows it
  /// at the full width of the screen.
  case enlargeArt = "draw.detail.enlargeArt"

  /// VoiceOver's label for the gear on Draw that opens Settings.
  case settingsButton = "draw.settings"

  /// The note action in card detail, on a card with no note (FR-DRAW-6).
  case addNote = "draw.detail.note"

  /// The note action in card detail, on a card with a note.
  case editNote = "draw.detail.note.edit"

  /// The heading over the note in card detail.
  case noteHeading = "draw.detail.note.heading"

  /// VoiceOver's hint on the note action of a card that was not saved, and
  /// so cannot take a note.
  case addNoteHint = "draw.detail.note.hint"

  /// VoiceOver's label for card detail's placeholder when the deck of a card
  /// of the day, and so its art, cannot be found (FR-JRN-10, A11Y-1).
  case artUnavailable = "draw.detail.artUnavailable"

  /// VoiceOver's label for the control that draws the card of the day,
  /// before it is drawn (FR-DAY-3).
  case dailyInvitation = "draw.daily.invitation"

  /// VoiceOver's label for the control that shows the card of the day, once it is drawn.
  case dailyDrawn = "draw.daily.drawn"

  /// VoiceOver's label for the control while it is not known whether today has a card.
  case dailyUnknown = "draw.daily.unknown"

  /// The one word the control for the card of the day shows, whatever it
  /// does; VoiceOver reads one of the lines above (#281).
  case dailyWord = "draw.daily.word"

  /// Shown and announced when the journal could not be read for the card of
  /// the day, so none was drawn (FR-JRN-9).
  case dailyUnreadable = "draw.daily.unreadable"

  /// VoiceOver's label for a card of the day: `cardLabel`, then that it is
  /// one, and its moon phase.
  case dailyCardLabel = "draw.daily.card.label"

  /// The moon-phase stamp: new moon (FR-DAY-4).
  case newMoon = "draw.moonPhase.newMoon"

  /// The moon-phase stamp: waxing crescent (FR-DAY-4).
  case waxingCrescent = "draw.moonPhase.waxingCrescent"

  /// The moon-phase stamp: first quarter (FR-DAY-4).
  case firstQuarter = "draw.moonPhase.firstQuarter"

  /// The moon-phase stamp: waxing gibbous (FR-DAY-4).
  case waxingGibbous = "draw.moonPhase.waxingGibbous"

  /// The moon-phase stamp: full moon (FR-DAY-4).
  case fullMoon = "draw.moonPhase.fullMoon"

  /// The moon-phase stamp: waning gibbous (FR-DAY-4).
  case waningGibbous = "draw.moonPhase.waningGibbous"

  /// The moon-phase stamp: last quarter (FR-DAY-4).
  case lastQuarter = "draw.moonPhase.lastQuarter"

  /// The moon-phase stamp: waning crescent (FR-DAY-4).
  case waningCrescent = "draw.moonPhase.waningCrescent"

  // MARK: Internal

  /// The bundle that holds DrawFeature's String Catalog.
  static var bundle: Bundle {
    .module
  }

  /// The line in the wearer's language.
  var string: String {
    Self.bundle.localizedString(forKey: rawValue, value: nil, table: nil)
  }

  /// The line as a view, looked up in DrawFeature's catalog.
  var text: Text {
    Text(LocalizedStringKey(rawValue), bundle: Self.bundle)
  }

  /// The line that names `phase`.
  static func moonPhase(_ phase: MoonPhase) -> DrawCopy {
    switch phase {
    case .newMoon: .newMoon
    case .waxingCrescent: .waxingCrescent
    case .firstQuarter: .firstQuarter
    case .waxingGibbous: .waxingGibbous
    case .fullMoon: .fullMoon
    case .waningGibbous: .waningGibbous
    case .lastQuarter: .lastQuarter
    case .waningCrescent: .waningCrescent
    }
  }
}
