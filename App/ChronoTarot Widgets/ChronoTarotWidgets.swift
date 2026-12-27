import SwiftUI
import WidgetKit
import Widgets

/// The widget extension's entry point: the card-of-the-day widget and the
/// control that draws a card, in the order the galleries list them.
@main
struct ChronoTarotWidgets: WidgetBundle {
  /// The control that draws a card, for Control Center, the Smart Stack and
  /// the Action button (FR-SYS-5). It is a button that opens the app, which
  /// draws: nothing is drawn or saved here (docs/adr/0034).
  struct DrawControl: ControlWidget {
    var body: some ControlWidgetConfiguration {
      StaticControlConfiguration(kind: DrawControlLabel.kind) {
        ControlWidgetButton(action: DrawControlIntent()) {
          DrawControlLabel()
        }
      }
      .displayName(DrawControlLabel.name)
      .description(DrawControlLabel.summary)
    }
  }

  var body: some Widget {
    CardOfTheDayWidget()
    DrawControl()
  }
}
