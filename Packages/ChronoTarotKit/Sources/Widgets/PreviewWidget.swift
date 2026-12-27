#if DEBUG && os(watchOS)
import Foundation
import Journal
import SwiftUI
import TarotCore
import WidgetKit

/// The widget as Xcode previews it: fixed entries, and no clock, calendar or
/// journal. Debug builds for the watch alone have it.
struct PreviewWidget: Widget {
  /// Fixed entries, which each preview steps through.
  struct StaticProvider: TimelineProvider {
    // MARK: Internal

    /// The invitation, a card, a reversed card with a long name, and a journal
    /// that cannot be read, a minute apart.
    static let entries: [CardOfTheDayEntry] = [
      CardOfTheDayEntry(date: moment(0), content: .invitation),
      card("The Moon", .upright, at: moment(1)),
      card("Knight of Pentacles", .reversed, at: moment(2)),
      CardOfTheDayEntry(date: moment(3), content: .unknown),
    ]

    func placeholder(in _: Context) -> CardOfTheDayEntry {
      CardOfTheDayTimeline.placeholder(at: Self.moment(0))
    }

    func getSnapshot(in context: Context, completion: @Sendable (CardOfTheDayEntry) -> Void) {
      completion(placeholder(in: context))
    }

    func getTimeline(in _: Context, completion: @Sendable (Timeline<CardOfTheDayEntry>) -> Void) {
      completion(Timeline(entries: Self.entries, policy: .never))
    }

    // MARK: Private

    private static func moment(_ minutes: Double) -> Date {
      Date(timeIntervalSince1970: 1_798_000_000 + minutes * 60)
    }

    private static func card(_ name: String, _ orientation: Orientation, at date: Date) -> CardOfTheDayEntry {
      let entry = JournalEntry(
        id: UUID(uuid: (0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1)),
        position: CardPosition.allCases[0],
        orientation: orientation,
        drawnAt: date,
        timeZoneID: "GMT",
        deckID: "preview",
        deckName: "Preview Deck",
        cardTitle: name,
        meaning: "",
        kind: .daily,
        note: nil,
      )
      let card = CardOfTheDayEntry.Card(entry, calendar: Calendar(identifier: .gregorian))
      return CardOfTheDayEntry(date: date, content: card.map { .card($0) } ?? .unknown)
    }
  }

  var body: some WidgetConfiguration {
    CardOfTheDayConfiguration.make(provider: StaticProvider())
      .supportedFamilies([.accessoryCircular, .accessoryCorner, .accessoryInline, .accessoryRectangular])
  }
}

#Preview("Circular", as: .accessoryCircular) {
  PreviewWidget()
} timeline: {
  PreviewWidget.StaticProvider.entries[0]
  PreviewWidget.StaticProvider.entries[1]
  PreviewWidget.StaticProvider.entries[2]
  PreviewWidget.StaticProvider.entries[3]
}

#Preview("Corner", as: .accessoryCorner) {
  PreviewWidget()
} timeline: {
  PreviewWidget.StaticProvider.entries[0]
  PreviewWidget.StaticProvider.entries[1]
  PreviewWidget.StaticProvider.entries[2]
  PreviewWidget.StaticProvider.entries[3]
}

#Preview("Inline", as: .accessoryInline) {
  PreviewWidget()
} timeline: {
  PreviewWidget.StaticProvider.entries[0]
  PreviewWidget.StaticProvider.entries[1]
  PreviewWidget.StaticProvider.entries[2]
  PreviewWidget.StaticProvider.entries[3]
}

#Preview("Rectangular", as: .accessoryRectangular) {
  PreviewWidget()
} timeline: {
  PreviewWidget.StaticProvider.entries[0]
  PreviewWidget.StaticProvider.entries[1]
  PreviewWidget.StaticProvider.entries[2]
  PreviewWidget.StaticProvider.entries[3]
}
#endif
