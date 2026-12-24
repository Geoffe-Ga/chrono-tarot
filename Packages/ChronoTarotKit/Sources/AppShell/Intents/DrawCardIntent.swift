public import AppIntents
import Foundation

/// The "Draw a card" App Intent (docs/SPEC.md 7.6, FR-SYS-1).
///
/// It draws through the composition root's draw service, which saves the card
/// to the journal, and answers with the card and its meaning. The system runs
/// it in the app's process, in the background: an app intent's default mode,
/// so the app never comes to the front and no scene is needed
/// (docs/adr/0029).
public struct DrawCardIntent: AppIntent {
  // MARK: Lifecycle

  /// An intent to run; the system makes one each time it is asked for.
  public init() {
    // It takes no parameters, and the system fills in `draws`.
  }

  // MARK: Public

  /// The intent's name in Shortcuts and Siri.
  public static let title = LocalizedStringResource(
    "intent.drawCard.title",
    defaultValue: "Draw a card",
    bundle: AppShellCopy.bundleDescription,
  )

  /// Draws a card, saves it, and answers with it.
  public func perform() async -> some IntentResult & ProvidesDialog {
    await .result(dialog: IntentDialog(draws.draw()))
  }

  // MARK: Internal

  /// The composition root's draws, which the app registers as it starts
  /// (``CompositionRoot/registerIntents(with:)``). The system runs no intent
  /// until they are there. A test sets them.
  @Dependency var draws: IntentDraws
}
