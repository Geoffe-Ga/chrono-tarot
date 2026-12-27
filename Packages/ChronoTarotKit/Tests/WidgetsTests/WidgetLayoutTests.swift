import TarotCore
import Testing
import TestSupport
import WidgetKit
@testable import Widgets

/// What each accessory family says before and after today's card is drawn,
/// and when that is not known (FR-SYS-4, FR-DAY-3), in the catalog's English.
struct WidgetLayoutTests {
  // MARK: Internal

  /// What a layout says in each of the widget's three states.
  struct Sayings {
    let layout: WidgetLayout
    let invitation: String
    let card: String
    let unknown: String?
  }

  @Test(arguments: [
    Sayings(layout: .circular, invitation: "Draw", card: "The Moon", unknown: nil),
    Sayings(layout: .corner, invitation: "Draw today's card", card: "The Moon", unknown: "Card of the day"),
    Sayings(layout: .inline, invitation: "Draw today's card", card: "The Moon", unknown: "Card of the day"),
    Sayings(
      layout: .rectangular,
      invitation: "Draw today's card",
      card: "The Moon · Waxing Gibbous",
      unknown: "Open ChronoTarot to check",
    ),
  ])
  func `each family invites, shows the card, or claims neither`(says: Sayings) throws {
    #expect(Self.words(says.layout.line(for: .invitation)) == says.invitation)
    #expect(try Self.words(says.layout.line(for: .card(Contents.card()))) == says.card)
    #expect(Self.words(says.layout.line(for: .unknown)) == says.unknown)
  }

  /// A11Y-4: the rectangular family has room to say a card is reversed, and
  /// VoiceOver says it in every family.
  @Test
  func `a reversed card says so`() throws {
    let reversed = try CardOfTheDayEntry.Content.card(Contents.card(.reversed))
    #expect(Self.words(WidgetLayout.rectangular.line(for: reversed)) == "The Moon, Reversed · Waxing Gibbous")
    let spoken = "The Moon, Reversed, Fixture Deck, card of the day, Waxing Gibbous"
    #expect(Self.words(WidgetLayout.spoken(reversed, isHidden: false)) == spoken)
  }

  @Test
  func `the card is read to VoiceOver in full, and while it is hidden the heading alone`() throws {
    let card = try CardOfTheDayEntry.Content.card(Contents.card())
    let spoken = "The Moon, Upright, Fixture Deck, card of the day, Waxing Gibbous"
    #expect(Self.words(WidgetLayout.spoken(card, isHidden: false)) == spoken)
    #expect(WidgetLayout.spoken(card, isHidden: true) == .copy(.title))
    for isHidden in [false, true] {
      #expect(WidgetLayout.spoken(.invitation, isHidden: isHidden) == .copy(.invitation))
      let unknown = WidgetLayout.spoken(.unknown, isHidden: isHidden)
      #expect(Self.words(unknown) == "Card of the day\nOpen ChronoTarot to check")
    }
  }

  @Test
  func `every line that tells of the card is private, and the widget's own words are not`() throws {
    let card = try Contents.card()
    let lines = [WidgetLine.name(card), .stamped(card), .label(card)]
    #expect(lines.map(\.isPrivate) == [true, true, true])
    #expect(!WidgetLine.copy(.invitation).isPrivate)
    #expect(!WidgetLine.headed(.unknown).isPrivate)
  }

  @Test
  func `every phase has its own name in the stamp`() {
    let names = MoonPhase.allCases.map { WidgetCopy.moonPhase($0).rawValue }
    #expect(names == MoonPhase.allCases.map { "widget.moonPhase.\($0.rawValue)" })
  }

  /// FR-DAY-4: only a card of the day has a stamp, so an ordinary draw is
  /// nothing the widget can show.
  @Test
  func `an ordinary draw is no card for the widget`() throws {
    #expect(try CardOfTheDayEntry.Card(.fixture(), calendar: Zones.calendar(in: "GMT")) == nil)
  }

  @Test
  func `a tap opens the card shown, and Draw when there is none`() throws {
    let card = try Contents.card()
    #expect(Contents.entry(.card(card)).link == .card(card.entryID))
    #expect(Contents.entry(.invitation).link == .draw)
    #expect(Contents.entry(.unknown).link == .draw)
  }

  #if os(watchOS)
  @Test
  func `each watch family has its layout`() {
    let families: [WidgetFamily] = [.accessoryCircular, .accessoryCorner, .accessoryInline, .accessoryRectangular]
    #expect(families.map(WidgetLayout.init) == WidgetLayout.allCases)
  }
  #endif

  // MARK: Private

  private static func words(_ line: WidgetLine?) -> String? {
    line?.string { WidgetCopyTests.drafted[$0] ?? "" }
  }
}
