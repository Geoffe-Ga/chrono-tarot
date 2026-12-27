public import AppIntents
import Foundation

/// The "Look up a card" App Intent (docs/SPEC.md 7.6, FR-SYS-2).
///
/// It takes a card and answers with its upright meaning in the active deck.
/// It draws nothing, saves nothing and changes no screen. Like
/// ``DrawCardIntent`` it runs in the app's process, in the background, on
/// what the app registered as it started (docs/adr/0029, docs/adr/0031).
public struct LookUpCardIntent: AppIntent {
  // MARK: Lifecycle

  /// An intent to run; the system makes one each time it is asked for.
  public init() {
    self.init(manager: .shared)
  }

  /// An intent whose dependencies are kept in `manager`, as for
  /// ``DrawCardIntent``.
  init(manager: AppDependencyManager) {
    _lookups = Dependency(manager: manager)
  }

  // MARK: Public

  /// The intent's name in Shortcuts and Siri.
  public static let title = LocalizedStringResource(
    "intent.lookUpCard.title",
    defaultValue: "Look up a card",
    bundle: AppShellCopy.bundleDescription,
  )

  /// The card to look up. Siri asks for it when the wearer names none.
  @Parameter(
    title: LocalizedStringResource(
      "intent.card.type",
      defaultValue: "Card",
      bundle: AppShellCopy.bundleDescription,
    ),
    requestValueDialog: IntentDialog(LocalizedStringResource(
      "intent.lookUpCard.whichCard",
      defaultValue: "Which card?",
      bundle: AppShellCopy.bundleDescription,
    )),
  )
  public var card: CardEntity

  /// Answers with the card's upright meaning.
  public func perform() async -> some IntentResult & ProvidesDialog {
    await .result(dialog: IntentDialog(lookups.meaning(ofCard: card.id)))
  }

  // MARK: Internal

  /// The composition root's lookups, which the app registers as it starts
  /// (``CompositionRoot/registerIntents(with:)``). A test sets them.
  @Dependency var lookups: IntentLookups
}
