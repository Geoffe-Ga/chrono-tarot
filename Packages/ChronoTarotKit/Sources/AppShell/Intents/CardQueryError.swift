import Foundation

/// Why Siri or Shortcuts could not be given any cards.
///
/// The system shows an error from a query in its own way, so this carries the
/// words to show. An empty list would say the deck has no such card.
enum CardQueryError: Error, CustomLocalizedStringResourceConvertible {
  /// The deck could not be opened.
  case deckFailed

  // MARK: Internal

  var localizedStringResource: LocalizedStringResource {
    LocalizedStringResource(
      "intent.card.deckFailed",
      defaultValue: "The deck could not be opened. Try again.",
      bundle: AppShellCopy.bundleDescription,
    )
  }
}
