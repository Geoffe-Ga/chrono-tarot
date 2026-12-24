import Foundation
import XCUIAutomation

@MainActor
extension XCUIApplication {
  /// How long a test waits for the system's text input after tapping a field.
  ///
  /// It must be shorter than the limit in ``patientTextInput``, so that a text
  /// input that never opens fails the test's own wait, and well over the 11 s
  /// one took on CI. A wait ends as soon as the text input is there, so only a
  /// failing test is slower for it.
  static let textInputTimeout: TimeInterval = 60

  /// The launch argument that gives the system 120 s to open its text input
  /// instead of 5 s. Every test that taps a text field launches with it, and
  /// then waits ``textInputTimeout`` (#217).
  ///
  /// The keyboard is not the app's. A tap on a text field asks another
  /// process, `QuickboardViewService`, for it, and `PUICQuickboardController`,
  /// in the system's PepperUICore, drops the request without a word if the
  /// answer takes over `quickboardPresentationTimeout`, 5 s by default. A
  /// stalled CI simulator passes that: the tap landed, the answer came 11 s
  /// later, and no keyboard ever opened. That happened though the test had
  /// started the process beforehand, so the limit itself has to go.
  ///
  /// The limit is a user default of the system's, not the app's, and a launch
  /// argument sets any default for that launch alone. The app has no code for
  /// it. When the limit does pass, the app's log says "presentation watchdog
  /// expired!".
  ///
  /// This commit alone gives watchOS 27 a hundredth of a second, to show on CI
  /// that watchOS 27 reads the argument: its test must fail with that line in
  /// the app's log. The next commit takes this out.
  static var patientTextInput: [String] {
    if #available(watchOS 27, *) {
      return ["-quickboardPresentationTimeout", "0.01"]
    }
    return ["-quickboardPresentationTimeout", "120"]
  }
}
