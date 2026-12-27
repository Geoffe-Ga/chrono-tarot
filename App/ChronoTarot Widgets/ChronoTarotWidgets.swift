import SwiftUI

/// The widget extension's entry point: the card-of-the-day widget and the
/// control that draws a card, in the order the galleries list them.
@main
struct ChronoTarotWidgets: WidgetBundle {
  var body: some Widget {
    CardOfTheDayWidget()
    DrawControl()
  }
}
