public import SwiftUI

/// A button that looks like what it holds, as the plain style's does, dims
/// while it is pressed, and tells `press` as a finger goes down on it and
/// comes off.
public struct CardPressStyle: ButtonStyle {
  // MARK: Lifecycle

  /// A style that tells `press` whether the button is pressed.
  public init(press: @escaping @MainActor (Bool) -> Void) {
    self.press = press
  }

  // MARK: Public

  public func makeBody(configuration: Configuration) -> some View {
    configuration.label
      .opacity(configuration.isPressed ? Self.pressedOpacity : 1)
      .onChange(of: configuration.isPressed) { press(configuration.isPressed) }
  }

  // MARK: Private

  /// How much of it shows while it is pressed.
  private static let pressedOpacity = 0.75

  private let press: @MainActor (Bool) -> Void
}
