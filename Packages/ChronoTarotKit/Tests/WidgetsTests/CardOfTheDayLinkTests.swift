import Foundation
import Testing
@testable import Widgets

/// The link a widget carries into the app (docs/adr/0033).
struct CardOfTheDayLinkTests {
  // MARK: Internal

  @Test
  func `each link survives the trip through its URL`() throws {
    for link in [CardOfTheDayLink.draw, .card(Self.id)] {
      #expect(try CardOfTheDayLink(#require(link.url)) == link)
    }
    #expect(CardOfTheDayLink.draw.url?.absoluteString == "chronotarot://card-of-the-day")
    #expect(CardOfTheDayLink.card(Self.id).url?.absoluteString == "chronotarot://card-of-the-day/\(Self.id)")
  }

  @Test(arguments: [
    "chronotarot:",
    "chronotarot://card-of-the-day/",
    "chronotarot://card-of-the-day/not-an-id",
    "chronotarot://card-of-the-day/00000000-0000-0000-0000-00000000000",
    "chronotarot://card-of-the-day/draw/00000000-0000-0000-0000-000000000001",
    "chronotarot://card-of-the-day/00000000-0000-0000-0000-000000000001/draw",
    "chronotarot://card-of-the-day/00000000-0000-0000-0000-000000000001?draw=1",
    "chronotarot://card-of-the-day/00000000-0000-0000-0000-000000000001#draw",
    "chronotarot://card-of-the-day?draw=1",
    "chronotarot://draw",
    "chronotarot://user@card-of-the-day",
    "https://card-of-the-day/00000000-0000-0000-0000-000000000001",
    "https://example.com",
  ])
  func `a URL the widget does not write is no link`(text: String) throws {
    #expect(try CardOfTheDayLink(#require(URL(string: text))) == nil)
  }

  // MARK: Private

  private static let id = UUID(uuid: (0xAB, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1))
}
