public import AppIntents
import Foundation

/// The "Draw a card" App Intent (docs/SPEC.md 7.6, FR-SYS-1), as a stub.
///
/// It answers with one fixed line and draws nothing: the draw, through the
/// draw service the interface uses, is #51's. It runs without opening the
/// app, the default, as FR-SYS-1 asks of the real one.
public struct DrawCardIntent: AppIntent {
  // MARK: Lifecycle

  /// An intent to run; the system makes one each time it is asked for.
  public init() {
    // The stub takes no parameters; #51 adds none either.
  }

  // MARK: Public

  /// The intent's name in Shortcuts and Siri.
  public static let title = LocalizedStringResource(
    "intent.drawCard.title",
    defaultValue: "Draw a card",
    bundle: AppShellCopy.bundleDescription,
  )

  /// Answers with the stub's one line.
  public func perform() -> some IntentResult & ProvidesDialog {
    .result(dialog: IntentDialog(Self.answer))
  }

  // MARK: Internal

  /// The stub's one answer, until #51 answers with the card drawn.
  static let answer = LocalizedStringResource(
    "intent.drawCard.answer",
    defaultValue: "Open ChronoTarot to draw a card.",
    bundle: AppShellCopy.bundleDescription,
  )
}
