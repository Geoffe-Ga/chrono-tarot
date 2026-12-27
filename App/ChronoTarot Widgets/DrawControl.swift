import SwiftUI
import WidgetKit
import Widgets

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
