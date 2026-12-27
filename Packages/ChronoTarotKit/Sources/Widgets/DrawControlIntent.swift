public import AppIntents
import Foundation

/// What a press of the draw control runs (docs/SPEC.md 7.6, FR-SYS-5): it
/// opens the app, and asks Draw for the ordinary draw the orb asks for.
///
/// It is an `OpenIntent`, so the system brings the app to the front and runs
/// it there. The control needs one: the system runs any other intent of a
/// control in the widget extension, which can neither draw nor save, and
/// shows none of its answer (docs/adr/0034). It draws nothing itself, and is
/// not offered in Shortcuts, where "Draw a card" is `DrawCardIntent`.
public struct DrawControlIntent: OpenIntent {
  // MARK: Lifecycle

  /// An intent to run; the control makes one, and the system another when
  /// the control is pressed.
  public init() {
    self.init(manager: .shared)
  }

  /// An intent whose dependencies are kept in `manager`: the shared one in
  /// the app, and one of its own in each test.
  init(manager: AppDependencyManager) {
    _requests = Dependency(manager: manager)
    self.target = .draw
  }

  // MARK: Public

  /// The control's action, as the system names it.
  public static let title = LocalizedStringResource(
    "control.draw.name",
    defaultValue: "Draw a card",
    bundle: WidgetCopy.bundleDescription,
  )

  /// Shortcuts and Siri have "Draw a card" already, which opens nothing.
  public static let isDiscoverable = false

  /// What it opens: always Draw.
  @Parameter(title: LocalizedStringResource(
    "control.draw.target",
    defaultValue: "Area",
    bundle: WidgetCopy.bundleDescription,
  ))
  public var target: DrawControlTarget

  /// Asks the app for one draw. Draw answers it on screen, so the intent has
  /// nothing to say.
  ///
  /// It is `async` as `OpenIntent`'s own `perform()` is, which only opens the
  /// app: were this one synchronous, an awaited call on the intent itself
  /// would reach that one instead.
  public func perform() async -> some IntentResult {
    await requests.request()
    return .result()
  }

  // MARK: Internal

  /// What the app registered as it started. The widget extension registers
  /// none, and the system runs no intent until its dependency is there.
  @Dependency var requests: DrawControlRequests
}
