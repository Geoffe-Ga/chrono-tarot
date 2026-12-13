import XCUIAutomation

/// The one way a test that counts interactions touches the app: each tap and
/// each turn of the Digital Crown goes through here, and is counted and
/// logged (S1).
///
/// The log names every interaction in order, so a test can check that each
/// one it made was counted: a wrapper that forgot to count would leave the
/// count low and an upper bound on it passing for nothing.
@MainActor
struct InteractionCounter {
  /// One interaction with the watch.
  enum Interaction: Equatable {
    /// A tap on an element.
    case tap

    /// One turn of the Digital Crown, however far.
    case crown
  }

  /// The interactions made, in order.
  private(set) var log: [Interaction] = []

  /// How many interactions were made.
  var count: Int {
    log.count
  }

  /// Taps `element`, counting one interaction.
  mutating func tap(_ element: XCUIElement) {
    log.append(.tap)
    element.tap()
  }

  /// Turns the Digital Crown by `rotations` (negative turns it back),
  /// counting one interaction.
  mutating func turnCrown(by rotations: CGFloat) {
    log.append(.crown)
    XCUIDevice.shared.rotateDigitalCrown(delta: rotations)
  }
}
