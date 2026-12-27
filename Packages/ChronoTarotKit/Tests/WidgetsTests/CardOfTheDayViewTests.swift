import Foundation
import SwiftUI
import Testing
import TestSupport
@testable import Widgets

/// What the widget draws in each accessory family.
@MainActor
struct CardOfTheDayViewTests {
  // MARK: Internal

  @Test
  func `the widget configures itself around any provider of its entries`() {
    _ = CardOfTheDayConfiguration.make(provider: StubProvider())
  }

  /// The corner's words are beside the view, where the face curves them, so
  /// on the watch they are not in what the view draws.
  @Test(arguments: WidgetLayout.allCases.filter { $0 != .corner })
  func `each family draws the invitation, the card and neither differently`(layout: WidgetLayout) throws {
    let invitation = try Self.pixels(.invitation, layout)
    let card = try Self.pixels(.card(Contents.card()), layout)
    let unknown = try Self.pixels(.unknown, layout)
    #expect(Self.differ(invitation, card))
    #expect(Self.differ(card, unknown))
    #expect(Self.differ(unknown, invitation))
  }

  /// NFR-8: what watchOS redacts on a locked watch or in Always On is the
  /// card, and only the card.
  @Test(arguments: WidgetLayout.allCases.filter { $0 != .corner })
  func `redacted for privacy, the card is hidden and the invitation is not`(layout: WidgetLayout) throws {
    let moon = try CardOfTheDayEntry.Content.card(Contents.card())
    #expect(try Self.redactionChanges(moon, layout))
    #expect(try !Self.redactionChanges(.invitation, layout))
    #expect(try !Self.redactionChanges(.unknown, layout))
  }

  /// The phase's symbol is beside the heading: two cards that differ in their
  /// phase alone look alike there once redacted.
  @Test
  func `redacted for privacy, the symbol of the phase is hidden too`() throws {
    let gibbous = try CardOfTheDayEntry.Content.card(Contents.card(on: 21))
    let crescent = try CardOfTheDayEntry.Content.card(Contents.card(on: 14))
    #expect(try Self.differ(Self.headingRow(gibbous), Self.headingRow(crescent)))
    #expect(try !Self.differ(Self.headingRow(gibbous, redacted: true), Self.headingRow(crescent, redacted: true)))
  }

  @Test
  func `the corner lays out its symbol`() throws {
    #expect(try !Self.pixels(.invitation, .corner).isEmpty)
  }

  /// The extension draws words and symbols, never a card's art (docs/adr/0033).
  @Test
  func `the widget's module loads no image but a symbol, and opens no deck`() throws {
    let directory = Repository.root.appending(path: "Packages/ChronoTarotKit/Sources/Widgets")
    let names = try FileManager.default.contentsOfDirectory(atPath: directory.path(percentEncoded: false))
    let sources = names.filter { $0.hasSuffix(".swift") }
    #expect(sources.contains("CardOfTheDayView.swift"))
    for name in sources {
      let source = try String(contentsOf: directory.appending(path: name), encoding: .utf8)
      for art in ["CardArt", "CardFace", "CardImage", "imageURL", "import DeckLibrary", "import DrawService"] {
        #expect(!source.contains(art), "\(name) uses \(art)")
      }
    }
  }

  /// WidgetKit alone reads the URL, so the wiring is read here.
  @Test
  func `the view carries its entry's link, once`() throws {
    let view = try Repository.sourceLines("Packages/ChronoTarotKit/Sources/Widgets/CardOfTheDayView.swift")
    #expect(view.filter { $0.contains(".widgetURL(") } == [".widgetURL(entry.link.url)"])
  }

  // MARK: Private

  /// How far a pixel's level may move between two drawings of one view. The
  /// circular background's edge rounds one level differently the first time
  /// a process draws it; hidden or changed words move whole levels.
  private static let rounding = 8

  /// Whether redacting for privacy changes what `content` shows.
  private static func redactionChanges(
    _ content: CardOfTheDayEntry.Content,
    _ layout: WidgetLayout,
  ) throws -> Bool {
    try differ(pixels(content, layout), pixels(content, layout, redacted: true))
  }

  /// The top third of what the rectangular family draws: its heading's row,
  /// and not the line under it, whose placeholder is as wide as its words.
  private static func headingRow(_ content: CardOfTheDayEntry.Content, redacted: Bool = false) throws -> Data {
    let drawn = try pixels(content, .rectangular, redacted: redacted)
    return Data(drawn.prefix(drawn.count / 3))
  }

  /// Whether two drawings differ by more than ``rounding`` anywhere.
  private static func differ(_ one: Data, _ other: Data) -> Bool {
    one.count != other.count || zip(one, other).contains { abs(Int($0) - Int($1)) > rounding }
  }

  /// The pixels `content` draws as `layout`, about as large as the
  /// rectangular family on a 40 mm watch.
  private static func pixels(
    _ content: CardOfTheDayEntry.Content,
    _ layout: WidgetLayout,
    redacted: Bool = false,
  ) throws -> Data {
    let view = CardOfTheDayView(entry: Contents.entry(content), layout: layout)
      .redacted(reason: redacted ? .privacy : [])
      .frame(width: 150, height: 70)
    let image = try #require(ImageRenderer(content: view).cgImage)
    return try #require(image.dataProvider?.data as Data?)
  }
}
