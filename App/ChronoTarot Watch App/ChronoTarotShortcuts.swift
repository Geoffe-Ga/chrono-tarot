import AppIntents
import AppShell
import Foundation

/// The App Shortcuts: both intents, with the phrases that start them from
/// Siri, listed in the Shortcuts app from the moment the app is installed
/// (docs/SPEC.md 7.6, FR-SYS-3).
///
/// Every phrase holds the app's name, which Apple requires, and at most one
/// parameter. This type is in the app target, not in AppShell beside the
/// intents, because Xcode puts only the app target's own App Shortcuts in the
/// app's metadata. The phrases are localized in `AppShortcuts.xcstrings` and
/// the titles in `Localizable.xcstrings`, both beside this file
/// (docs/adr/0031).
struct ChronoTarotShortcuts: AppShortcutsProvider {
  /// The shortcuts, in the order Shortcuts lists them.
  static var appShortcuts: [AppShortcut] {
    AppShortcut(
      intent: DrawCardIntent(),
      phrases: [
        "Draw a card in \(.applicationName)",
        "Draw a card with \(.applicationName)",
        "Draw a tarot card with \(.applicationName)",
      ],
      shortTitle: LocalizedStringResource("intent.drawCard.title", defaultValue: "Draw a card"),
      systemImageName: "sparkles",
    )
    AppShortcut(
      intent: LookUpCardIntent(),
      phrases: [
        "Look up a card in \(.applicationName)",
        "What does the \(\.$card) mean in \(.applicationName)",
        "What does \(\.$card) mean in \(.applicationName)",
        "Look up the \(\.$card) in \(.applicationName)",
        "Look up \(\.$card) in \(.applicationName)",
      ],
      shortTitle: LocalizedStringResource("intent.lookUpCard.title", defaultValue: "Look up a card"),
      systemImageName: "text.magnifyingglass",
    )
  }
}
