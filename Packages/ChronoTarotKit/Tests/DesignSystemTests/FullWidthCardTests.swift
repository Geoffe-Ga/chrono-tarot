import Foundation
import SwiftUI
import Testing
import TestSupport
@testable import DesignSystem

/// A card's art at the full width of the screen, opened by a tap on it in
/// card detail.
@MainActor
struct FullWidthCardTests {
  // MARK: Internal

  /// As wide as the screen, and so higher than it on every watch: it scrolls.
  @Test(arguments: WatchScreen.watchOS26)
  func `the card fills the width of every watch, and is higher than it`(screen: WatchScreen) throws {
    let size = try #require(Rendered.size(of: Self.view().card, width: screen.width))
    #expect(Double(size.width) == screen.width)
    #expect(abs(Double(size.height) - screen.width / Self.aspectRatio) <= 1)
    #expect(Double(size.height) > screen.height)
  }

  @Test
  func `a reversed card opens reversed`() {
    #expect(FullWidthCard.turn(isReversed: false) == 0)
    #expect(FullWidthCard.turn(isReversed: true) == 180)
  }

  /// At full width every watch asks for more than the 532 pixels a deck's card
  /// is high (docs/SPEC.md 8.3), so the decode gives every pixel there is.
  @Test(arguments: WatchScreen.watchOS26)
  func `every pixel the deck ships is decoded`(screen: WatchScreen) async throws {
    let needed = Int((screen.width / Self.aspectRatio * 2).rounded(.up))
    let image = try await CardImageDecoder().decode(Self.card, maxPixelSize: needed)
    #expect(image.pixelWidth == 308)
    #expect(image.pixelHeight == 532)
  }

  @Test
  func `closing drops the image, and opening again decodes it`() async {
    let decoder = CountingCardDecoder()
    let loader = CardArtLoader { url, size throws(CardImageError) in
      try await decoder.decode(url, maxPixelSize: size)
    }
    await loader.load(Self.card, maxPixelSize: 400)
    #expect(loader.isDecoded)
    loader.drop()
    #expect(loader.art == .loading)
    await loader.load(Self.card, maxPixelSize: 400)
    #expect(loader.isDecoded)
    #expect(await decoder.decodes == 2)
  }

  @Test
  func `only art on show opens: a placeholder does not`() async throws {
    let opening = CardArtEnlargement.closed.opening
    let decoded = try await CardArtLoader.Art.decoded(CardImageDecoder().decode(Self.card, maxPixelSize: 100))
    #expect(FlippableCardFace.opens(opening, art: decoded)?.label == "Enlarge")
    #expect(FlippableCardFace.opens(nil, art: decoded) == nil)
    #expect(FlippableCardFace.opens(opening, art: .loading) == nil)
    #expect(FlippableCardFace.opens(opening, art: .failed(.undecodable(Self.card))) == nil)
  }

  @Test
  func `a tap on the page's art opens the enlargement`() {
    var isOpen = false
    let enlargement = CardArtEnlargement(
      isOpen: Binding { isOpen } set: { isOpen = $0 },
      buttonLabel: "Enlarge",
      cardLabel: "The Fool",
    )
    let page = CardDetailPage(art: Self.art, enlargement: enlargement) { EmptyView() } content: { EmptyView() }
    #expect(!isOpen)
    page.face.opening?.open()
    #expect(isOpen)
  }

  /// `ImageRenderer` presents no sheet and presses no button, so what ties the
  /// parts together is read. The tint is cleared outside the sheet, so its
  /// close button can be read (docs/adr/0040).
  @Test
  func `the page presents the card in a sheet on its ground, and the sheet drops it`() throws {
    let page = try Self.lines(of: "CardDetailPage")
    let look = try #require(page.firstIndex(of: ".deckLook(look)"))
    let sheet = try #require(page.firstIndex(of: ".sheet(isPresented: enlargement.$isOpen) {"))
    let clear = try #require(page.firstIndex(of: ".tint(nil)"))
    #expect(look < sheet && sheet < clear)
    #expect(page
      .contains("FullWidthCard(art: art, label: enlargement.cardLabel).deckLook(look).sheetGround(look)"))
    #expect(try Self.lines(of: "FullWidthCard").contains(".onDisappear { loader.drop() }"))
    let face = try Self.lines(of: "FlippableCardFace")
    #expect(face.contains("Button { opens?.open() } label: {"))
    #expect(face.contains(".allowsHitTesting(opens != nil)"))
    #expect(face.contains("opening: opens,"))
  }

  // MARK: Private

  private static let aspectRatio = 11.0 / 19.0

  /// A real 308 × 532 card from the development pack.
  private static let card = Repository.developmentDecks.appending(path: "development/cards/major.00.heic")

  private static let art = CardDetailArt(imageURL: card, aspectRatio: aspectRatio, isReversed: false)

  private static func view() -> FullWidthCard {
    FullWidthCard(art: art, label: "The Fool")
  }

  private static func lines(of file: String) throws -> [String] {
    try Repository.sourceLines("Packages/ChronoTarotKit/Sources/DesignSystem/\(file).swift")
  }
}
