public import Foundation
public import SwiftUI

/// The draw control's face, and what the system lists it as (FR-SYS-5).
///
/// The control itself is in the widget extension: `ControlWidget` needs
/// macOS 26, and the package also builds for the Mac host (docs/adr/0034).
public struct DrawControlLabel: View {
  // MARK: Lifecycle

  /// The label.
  public init() {
    // Its words and symbol are fixed.
  }

  // MARK: Public

  /// The control's identity, which the system keeps wherever the wearer has
  /// put it, so it never changes.
  public static let kind = "DrawCard"

  /// The control's name where the wearer chooses controls.
  public static var name: LocalizedStringResource {
    DrawControlIntent.title
  }

  /// The control's description there.
  public static var summary: LocalizedStringResource {
    LocalizedStringResource(
      "control.draw.summary",
      defaultValue: "Opens ChronoTarot and draws a card.",
      bundle: WidgetCopy.bundleDescription,
    )
  }

  public var body: some View {
    Label {
      WidgetCopy.drawControlName.text
    } icon: {
      Image(systemName: Self.symbol)
    }
  }

  // MARK: Internal

  /// The symbol "Draw a card" has in Shortcuts.
  static let symbol = "sparkles"
}
