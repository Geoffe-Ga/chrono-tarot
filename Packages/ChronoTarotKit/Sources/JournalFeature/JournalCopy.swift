import Foundation
import SwiftUI
import TarotCore

/// Every line of text the Journal area shows or reads out, by its key in
/// JournalFeature's own String Catalog, `Localizable.xcstrings` (NFR-7,
/// docs/adr/0019).
///
/// The views read their words only through this type, so a test can check
/// that each line is in the catalog and that the catalog holds nothing else.
enum JournalCopy: String, CaseIterable {
  /// VoiceOver's label for entry detail's placeholder when the entry's deck,
  /// and so its art, cannot be found (FR-JRN-10, A11Y-1).
  case artUnavailable = "journal.detail.artUnavailable"

  /// VoiceOver's label for the card's art in entry detail, a button that
  /// shows it at the full width of the screen.
  case enlargeArt = "journal.detail.enlargeArt"

  /// The heading over the meaning in entry detail: the meaning as it was
  /// when the card was drawn (FR-JRN-3).
  case meaningHeading = "journal.detail.meaning"

  /// The heading over the note in entry detail (FR-JRN-3).
  case noteHeading = "journal.detail.note"

  /// Shown when the journal cannot be read (ARCH-9).
  case loadFailed = "journal.loadFailed"

  /// Shown when the journal could not be opened at all: it says so, and
  /// that the journal has not been changed (NFR-9).
  case unopenable = "journal.unopenable"

  /// Shown at the end of the Journal when a page of older draws cannot be
  /// read (ARCH-9).
  case pageFailed = "journal.pageFailed"

  /// Shown when the journal holds no draws yet (FR-JRN-8).
  case empty = "journal.empty"

  /// VoiceOver's label for an entry: a format whose placeholders take the
  /// card's name, its orientation and the deck's name
  /// (`JournalRow.accessibilityLabel`, A11Y-1, owner ruling 3 on #29).
  case entryLabel = "journal.entry.label"

  /// VoiceOver's label for a card of the day: `entryLabel`, then that it is
  /// one, and its moon phase (FR-DAY-4).
  case dailyEntryLabel = "journal.daily.entry.label"

  /// The card was drawn the way up it is printed. Read by VoiceOver only.
  case upright = "journal.orientation.upright"

  /// The label under a reversed entry's name: the card was drawn upside
  /// down (A11Y-4, owner ruling 3 on #29).
  case reversed = "journal.orientation.reversed"

  /// Closes the note editor, or a confirmation to delete, changing nothing.
  case cancel = "journal.cancel"

  /// Deletes an entry: the swipe action, and the confirmations' button
  /// (FR-JRN-5).
  case delete = "journal.delete"

  /// Asks to delete every entry (FR-JRN-7).
  case deleteAll = "journal.delete.all"

  /// The question before every entry is deleted: a plural whose placeholder
  /// takes the journal's count, saying it cannot be undone (FR-JRN-7).
  case confirmDeleteAll = "journal.delete.confirmAll"

  /// The question before the selected entries are deleted: a plural whose
  /// placeholder takes the count (FR-JRN-6).
  case confirmDeleteSelected = "journal.delete.confirmSelected"

  /// Asks to delete the entry whose detail shows.
  case deleteEntry = "journal.delete.entry"

  /// Shown when the journal could not be counted before Delete All, so
  /// nothing was asked or deleted (ARCH-9, FR-JRN-9).
  case countFailed = "journal.delete.countFailed"

  /// Shown when entries could not be deleted (ARCH-9, FR-JRN-9).
  case deleteFailed = "journal.delete.failed"

  /// Asks to delete the selected entries: a plural whose placeholder takes
  /// the count (FR-JRN-6).
  case deleteSelected = "journal.delete.selected"

  /// Opens the note editor on an entry with no note (FR-JRN-4).
  case addNote = "journal.note.add"

  /// Deletes the note, in the editor.
  case deleteNote = "journal.note.delete"

  /// Opens the note editor on an entry's note.
  case editNote = "journal.note.edit"

  /// Shown and announced when the note's entry is gone (FR-JRN-9).
  case noteEntryGone = "journal.note.entryGone"

  /// The label of the editor's text field.
  case noteField = "journal.note.field"

  /// VoiceOver's hint on the editor's text field: the limit.
  case noteFieldHint = "journal.note.field.hint"

  /// The characters the note has left: a plural whose placeholder takes the
  /// count.
  case noteRemaining = "journal.note.remaining"

  /// Saves the note, in the editor.
  case saveNote = "journal.note.save"

  /// Shown and announced when a note could not be written (FR-JRN-9).
  case noteSaveFailed = "journal.note.saveFailed"

  /// Shown when the draft is longer than a note keeps.
  case noteShortened = "journal.note.shortened"

  /// Starts choosing entries to delete (FR-JRN-6).
  case select = "journal.select"

  /// Stops choosing entries to delete.
  case selectDone = "journal.select.done"

  /// Chooses every entry the journal holds (FR-JRN-6, re: #279).
  case selectAll = "journal.select.all"

  /// Unchooses every entry, once all are chosen.
  case deselectAll = "journal.select.none"

  /// Shown when the journal could not be read for Select All, so nothing more
  /// was chosen (ARCH-9, FR-JRN-9).
  case selectAllFailed = "journal.select.allFailed"

  /// The moon-phase stamp: new moon (FR-DAY-4).
  case newMoon = "journal.moonPhase.newMoon"

  /// The moon-phase stamp: waxing crescent (FR-DAY-4).
  case waxingCrescent = "journal.moonPhase.waxingCrescent"

  /// The moon-phase stamp: first quarter (FR-DAY-4).
  case firstQuarter = "journal.moonPhase.firstQuarter"

  /// The moon-phase stamp: waxing gibbous (FR-DAY-4).
  case waxingGibbous = "journal.moonPhase.waxingGibbous"

  /// The moon-phase stamp: full moon (FR-DAY-4).
  case fullMoon = "journal.moonPhase.fullMoon"

  /// The moon-phase stamp: waning gibbous (FR-DAY-4).
  case waningGibbous = "journal.moonPhase.waningGibbous"

  /// The moon-phase stamp: last quarter (FR-DAY-4).
  case lastQuarter = "journal.moonPhase.lastQuarter"

  /// The moon-phase stamp: waning crescent (FR-DAY-4).
  case waningCrescent = "journal.moonPhase.waningCrescent"

  // MARK: Internal

  /// The bundle that holds JournalFeature's String Catalog.
  static var bundle: Bundle {
    .module
  }

  /// The line in the wearer's language.
  var string: String {
    Self.bundle.localizedString(forKey: rawValue, value: nil, table: nil)
  }

  /// The line as a view, looked up in JournalFeature's catalog.
  var text: Text {
    Text(LocalizedStringKey(rawValue), bundle: Self.bundle)
  }

  /// The line that names `orientation`.
  static func orientation(_ orientation: Orientation) -> JournalCopy {
    switch orientation {
    case .upright: .upright
    case .reversed: .reversed
    }
  }

  /// The line that names `phase`.
  static func moonPhase(_ phase: MoonPhase) -> JournalCopy {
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

  /// The line, a plural, with `count` in its placeholder, formatted for the
  /// locale (NFR-7).
  func counting(_ count: Int) -> String {
    counting(count, format: string)
  }

  /// `format`, a plural's line, with `count` in its placeholder.
  func counting(_ count: Int, format: String) -> String {
    String.localizedStringWithFormat(format, count)
  }
}
