import DesignSystem
public import SwiftUI
import TarotCore
import WidgetKit

/// The card-of-the-day widget, laid out for the accessory family it shows
/// in (FR-SYS-4): the invitation, today's card, or, when the journal cannot
/// be read, neither. It shows words and symbols alone, never the card's art,
/// so it stays small in the extension's memory (docs/adr/0033).
///
/// `WidgetLayout` decides the words. Today's card is marked private, so the
/// system can hide it.
public struct CardOfTheDayView: View {
  // MARK: Lifecycle

  /// The view of one entry of the timeline, in the family it is shown in.
  public init(entry: CardOfTheDayEntry) {
    self.init(entry: entry, layout: nil)
  }

  /// The view of `entry` as `layout`, or, for `nil`, as its family's.
  init(entry: CardOfTheDayEntry, layout: WidgetLayout?) {
    self.entry = entry
    self.fixedLayout = layout
  }

  // MARK: Public

  public var body: some View {
    content
      .accessibilityElement(children: .ignore)
      .accessibilityLabel(WidgetLayout.spoken(entry.content, isHidden: isHidden).text)
      .containerBackground(.fill.tertiary, for: .widget)
      .widgetURL(entry.link.url)
  }

  // MARK: Private

  /// How far a long name may shrink before it is cut short.
  private static let smallestScale = 0.5

  private static let circularLines = 3
  private static let rectangularLines = 2

  @Environment(\.redactionReasons) private var redactionReasons

  #if os(watchOS)
  @Environment(\.widgetFamily) private var family
  #endif

  private let entry: CardOfTheDayEntry
  private let fixedLayout: WidgetLayout?

  private var isHidden: Bool {
    redactionReasons.contains(.privacy)
  }

  private var layout: WidgetLayout {
    #if os(watchOS)
    fixedLayout ?? WidgetLayout(family)
    #else
    fixedLayout ?? .rectangular
    #endif
  }

  @ViewBuilder
  private var content: some View {
    switch layout {
    case .circular: circular
    case .corner: corner
    case .inline: line
    case .rectangular: rectangular
    }
  }

  /// The layout's words, marked private when they tell of the card.
  @ViewBuilder
  private var line: some View {
    if let words = layout.line(for: entry.content) {
      words.text.privacySensitive(words.isPrivate)
    }
  }

  private var symbol: some View {
    Image(systemName: WidgetLayout.symbolName)
      .widgetAccentable()
      // The widget's own label says all it shows.
      .accessibilityHidden(true)
  }

  private var circular: some View {
    ZStack {
      AccessoryWidgetBackground()
      VStack(spacing: .zero) {
        if case .card = entry.content {
          // The name takes all the room there is.
        } else {
          symbol
        }
        line
          .font(Typography.caption)
          .multilineTextAlignment(.center)
          .lineLimit(Self.circularLines)
          .minimumScaleFactor(Self.smallestScale)
      }
      .padding(Spacing.small)
    }
  }

  private var corner: some View {
    #if os(watchOS)
    symbol.font(Typography.cardTitle).widgetLabel { line }
    #else
    // The Mac has no corner; the package's tests lay out its parts.
    VStack {
      symbol.font(Typography.cardTitle)
      line
    }
    #endif
  }

  private var rectangular: some View {
    VStack(alignment: .leading, spacing: Spacing.small) {
      HStack(spacing: Spacing.small) {
        stamp
        WidgetCopy.title.text
      }
      .font(Typography.heading)
      .widgetAccentable()
      line
        .font(Typography.body)
        .lineLimit(Self.rectangularLines)
        .minimumScaleFactor(Self.smallestScale)
    }
    .frame(maxWidth: .infinity, alignment: .leading)
  }

  /// The symbol of the card's moon phase, beside the heading; its name is in
  /// the line under it (FR-DAY-4).
  @ViewBuilder
  private var stamp: some View {
    if case let .card(card) = entry.content {
      Image(systemName: card.moonPhase.symbolName)
        .privacySensitive()
        .accessibilityHidden(true)
    }
  }
}
