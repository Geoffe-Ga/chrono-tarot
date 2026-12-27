import WidgetKit
import Widgets

/// The system's side of a widget reload (docs/adr/0033): WidgetKit, which
/// only the live app may tell.
enum WidgetReload {
  /// Has WidgetKit ask the card-of-the-day widget for its timeline again,
  /// and for the mornings the Smart Stack may bring it forward on.
  @Sendable
  static func cardOfTheDay() {
    WidgetCenter.shared.reloadTimelines(ofKind: CardOfTheDayTimeline.kind)
    WidgetCenter.shared.invalidateRelevance(ofKind: CardOfTheDayTimeline.kind)
  }
}
