import SwiftUI
import TarotCore

/// One line the widget shows or reads out: words of its own, or today's card.
///
/// The card's lines are private, so the system can hide them on a locked
/// watch or in Always On; the widget's own words say nothing about the
/// wearer and are not (docs/adr/0033).
enum WidgetLine: Equatable {
  /// A line from the module's catalog.
  case copy(WidgetCopy)

  /// The heading, then a line from the catalog, for VoiceOver to read as one
  /// label.
  case headed(WidgetCopy)

  /// The card's name.
  case name(CardOfTheDayEntry.Card)

  /// The card's name and its moon phase, as in "The Moon · Waxing Gibbous".
  case stamped(CardOfTheDayEntry.Card)

  /// The card as VoiceOver reads it (A11Y-1).
  case label(CardOfTheDayEntry.Card)

  // MARK: Internal

  /// Whether the line tells of the wearer's card.
  var isPrivate: Bool {
    switch self {
    case .copy,
         .headed: false
    case .label,
         .name,
         .stamped: true
    }
  }

  /// The line as a view, not yet marked private.
  var text: Text {
    switch self {
    case let .copy(copy): copy.text
    case .headed,
         .label,
         .name,
         .stamped: Text(verbatim: string { $0.string })
    }
  }

  /// The line's words, with `words` giving each line of the catalog: its own
  /// in the app, and English in a test, because Xcode 26.3 leaves the
  /// catalog uncompiled on the Mac.
  func string(_ words: (WidgetCopy) -> String) -> String {
    switch self {
    case let .copy(copy):
      return words(copy)

    case let .headed(copy):
      // VoiceOver pauses at a line break in every language.
      return [words(.title), words(copy)].joined(separator: "\n")

    case let .name(card):
      return card.name

    case let .stamped(card):
      let phase = words(.moonPhase(card.moonPhase))
      switch card.orientation {
      case .upright: return String(format: words(.stamped), card.name, phase)
      case .reversed: return String(format: words(.stampedReversed), card.name, words(.reversed), phase)
      }

    case let .label(card):
      return String(
        format: words(.cardLabel),
        card.name,
        words(.orientation(card.orientation)),
        card.deckName,
        words(.moonPhase(card.moonPhase)),
      )
    }
  }
}
