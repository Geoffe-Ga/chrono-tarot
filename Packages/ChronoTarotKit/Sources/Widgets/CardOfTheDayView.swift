import DesignSystem
public import SwiftUI
import WidgetKit

/// The card-of-the-day widget in the rectangular accessory family: a heading
/// and, until #54 draws the card of the day, the invitation to draw it
/// (FR-DAY-3, FR-SYS-4).
public struct CardOfTheDayView: View {
  // MARK: Lifecycle

  /// The view of one entry of the timeline.
  public init(entry: CardOfTheDayEntry) {
    self.entry = entry
  }

  // MARK: Public

  public var body: some View {
    VStack(alignment: .leading, spacing: Spacing.small) {
      WidgetCopy.title
        .text
        .font(Typography.heading)
        .widgetAccentable()
      switch entry.content {
      case .invitation:
        WidgetCopy.invitation
          .text
          .font(Typography.body)
          .foregroundStyle(Palette.secondaryText)
      }
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    .accessibilityElement(children: .combine)
    .containerBackground(.fill.tertiary, for: .widget)
  }

  // MARK: Private

  private let entry: CardOfTheDayEntry
}
