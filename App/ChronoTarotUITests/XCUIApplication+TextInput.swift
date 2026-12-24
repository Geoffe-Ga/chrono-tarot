import XCUIAutomation

extension XCUIApplication {
  /// The system process that draws the keyboard over the app.
  private static let textInputService = "com.apple.QuickboardViewService"

  /// Starts the system's keyboard process, and answers whether it came up, so
  /// that a tap on a text field finds it running (#217).
  ///
  /// The keyboard is not the app's. A tap on a text field asks the system's
  /// `QuickboardViewService` for it, and `PUICQuickboardController`, in the
  /// system's PepperUICore, gives up without a word if the keyboard's view
  /// controller is not ready within 5 s. No test before this one opens the
  /// keyboard, so the tap also has to launch that process. On CI's watchOS 27
  /// simulator that launch alone took over 3 s of the 5, and in 3 of 81 runs
  /// the limit passed: the tap had landed, and no keyboard ever opened.
  ///
  /// Launching it here takes the launch out of the 5 s. It stays running
  /// behind the app, and the tap still has to open the keyboard by itself.
  ///
  /// Call it before `launch()`: it puts the keyboard's process, not the app,
  /// on screen.
  @MainActor
  static func startTextInputService(timeout: TimeInterval) -> Bool {
    let service = XCUIApplication(bundleIdentifier: textInputService)
    service.launch()
    return service.wait(for: .runningForeground, timeout: timeout)
  }
}
