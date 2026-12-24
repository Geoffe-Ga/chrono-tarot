public import SwiftUI
public import WidgetKit

/// The card-of-the-day widget's configuration, for the Smart Stack and the
/// watch face (docs/SPEC.md 7.6, FR-SYS-4): its kind, its name and
/// description where the wearer chooses widgets, and its view.
///
/// The widget extension's `Widget` returns this, handing in a timeline
/// provider that reads the clock and the wearer's calendar (ARCH-6), and
/// names the families it supports, which exist on watchOS alone; a test
/// hands in a stub provider (docs/adr/0027).
public enum CardOfTheDayConfiguration {
  /// The configuration, with its entries from `provider`.
  @MainActor
  public static func make<Provider: TimelineProvider>(
    provider: Provider,
  ) -> some WidgetConfiguration where Provider.Entry == CardOfTheDayEntry {
    StaticConfiguration(kind: CardOfTheDayTimeline.kind, provider: provider, content: CardOfTheDayView.init)
      .configurationDisplayName(WidgetCopy.name.text)
      .description(WidgetCopy.summary.text)
  }
}
