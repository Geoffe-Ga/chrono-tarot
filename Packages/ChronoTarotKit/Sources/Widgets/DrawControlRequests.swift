/// Where a press of the draw control goes once it has opened the app
/// (FR-SYS-5, docs/adr/0034): to what the app registered as it started.
///
/// ``DrawControlIntent`` is compiled into the widget extension too, which
/// registers none of these. So a press can ask for a draw in the app's
/// process alone, and the extension holds nothing that could draw or save.
@MainActor
public final class DrawControlRequests {
  // MARK: Lifecycle

  /// The requests that `ask` answers.
  public init(ask: @escaping @MainActor () -> Void) {
    self.ask = ask
  }

  // MARK: Public

  /// Asks for one draw, now. Nothing is kept, so nothing can be asked again.
  public func request() {
    ask()
  }

  // MARK: Private

  private let ask: @MainActor () -> Void
}
