import Foundation
import SwiftUI
import Testing
import TestSupport
@testable import DesignSystem

/// When a card's art is not on show, its frame is filled in the deck's
/// colours where they are known, and in the neutral placeholder colour where
/// they are not (FR-JRN-10). Art that is gone carries an emblem, and
/// VoiceOver reads it as gone; art on its way is plain and decorative.
@MainActor
struct CardPlaceholderTests {
  // MARK: Internal

  @Test
  func `a deck's colours fill the placeholder as a gradient, and no colours leave it neutral`() {
    #expect(CardPlaceholder.fill(for: Self.gradient) == .gradient(Self.gradient))
    #expect(CardPlaceholder.fill(for: [Self.gradient[0]]) == .gradient([Self.gradient[0]]))
    #expect(CardPlaceholder.fill(for: []) == .neutral)
  }

  @Test
  func `art with a file is decorative, filled with the deck's colours until it decodes`() {
    let art = CardDetailArt(imageURL: Self.url, aspectRatio: 0.6, isReversed: true, tint: Self.gradient)
    #expect(art.imageURL == Self.url)
    #expect(art.tint == Self.gradient)
    #expect(art.unavailableLabel == nil)
    #expect(CardDetailArt(imageURL: Self.url, aspectRatio: 0.6, isReversed: false).tint.isEmpty)
  }

  @Test
  func `a placeholder has no file, and only art that is gone has a label`() {
    let gone = CardDetailArt.placeholder(aspectRatio: 0.6, isReversed: true, tint: [], unavailableLabel: "Gone")
    #expect(gone.imageURL == nil)
    #expect(gone.isReversed)
    #expect(gone.unavailableLabel == "Gone")
    let finding = CardDetailArt.placeholder(
      aspectRatio: 0.6,
      isReversed: false,
      tint: Self.gradient,
      unavailableLabel: nil,
    )
    #expect(finding.imageURL == nil)
    #expect(finding.tint == Self.gradient)
    #expect(finding.unavailableLabel == nil)
  }

  /// Art with a file is read as gone only once its file fails to decode;
  /// art with no file is read as gone when it has a label, and is
  /// decorative while on its way.
  @Test
  func `the face is read as gone only when its art is gone`() throws {
    let failed = CardArtLoader.Art.failed(.undecodable(Self.url))
    #expect(FlippableCardFace.spokenLabel("Gone", imageURL: nil, art: .loading) == "Gone")
    #expect(FlippableCardFace.spokenLabel(nil, imageURL: nil, art: .loading) == nil)
    #expect(FlippableCardFace.spokenLabel("Gone", imageURL: Self.url, art: .loading) == nil)
    #expect(FlippableCardFace.spokenLabel("Gone", imageURL: Self.url, art: failed) == "Gone")
    #expect(FlippableCardFace.spokenLabel(nil, imageURL: Self.url, art: failed) == nil)
    let decoded = try CardArtLoader.Art.decoded(DecodedCardImage(Self.image()))
    #expect(
      FlippableCardFace.spokenLabel("Gone", imageURL: Self.url, art: decoded) == nil,
      "art that decodes is decorative",
    )
  }

  @Test
  func `art read as gone keeps everything else`() {
    let art = CardDetailArt(imageURL: Self.url, aspectRatio: 0.6, isReversed: true, tint: Self.gradient)
    let labelled = art.readingGone(as: "Gone")
    #expect(labelled == CardDetailArt(
      imageURL: Self.url,
      aspectRatio: 0.6,
      isReversed: true,
      tint: Self.gradient,
      unavailableLabel: "Gone",
    ))
    let placeholder = CardDetailArt.placeholder(aspectRatio: 0.6, isReversed: false, tint: [], unavailableLabel: nil)
    #expect(placeholder.readingGone(as: "Gone").imageURL == nil)
    #expect(placeholder.readingGone(as: "Gone").unavailableLabel == "Gone")
  }

  @Test
  func `the detail page's face carries its art's placeholder`() {
    let art = CardDetailArt.placeholder(
      aspectRatio: 0.6,
      isReversed: true,
      tint: Self.gradient,
      unavailableLabel: "Gone",
    )
    let page = CardDetailPage(art: art, enlargement: .closed) { Text(verbatim: "The Tower") } content: { EmptyView() }
    #expect(page.face.imageURL == nil)
    #expect(page.face.isReversed)
    #expect(page.face.tint == Self.gradient)
    #expect(page.face.unavailableLabel == "Gone")
    let plain = FlippableCardFace(imageURL: Self.url, aspectRatio: 0.6, isReversed: false)
    #expect(plain.imageURL == Self.url)
    #expect(plain.tint.isEmpty)
    #expect(plain.unavailableLabel == nil)
  }

  /// The placeholder is drawn, not only decided: the deck's gradient draws
  /// other pixels than the neutral colour, and the emblem other pixels than
  /// none.
  @Test
  func `the gradient and the emblem are drawn`() throws {
    let neutral = try Self.pixels(CardPlaceholder(tint: [], showsEmblem: false))
    let tinted = try Self.pixels(CardPlaceholder(tint: Self.gradient, showsEmblem: false))
    let emblem = try Self.pixels(CardPlaceholder(tint: [], showsEmblem: true))
    #expect(neutral != tinted)
    #expect(neutral != emblem)
  }

  /// Every state of a detail page's art lays out: a placeholder on its way,
  /// art that is gone, and art with a file.
  @Test(arguments: [
    CardDetailArt.placeholder(aspectRatio: 0.6, isReversed: false, tint: [], unavailableLabel: nil),
    CardDetailArt.placeholder(aspectRatio: 0.6, isReversed: true, tint: [], unavailableLabel: "Gone"),
    CardDetailArt(imageURL: URL(filePath: "/test/cards/major.16.heic"), aspectRatio: 0.6, isReversed: true),
  ])
  func `the face lays out whatever its art`(art: CardDetailArt) throws {
    let size = try #require(Rendered.size(of: FlippableCardFace(art: art), width: 60))
    #expect(size.height == 100)
  }

  // MARK: Private

  private static let url = URL(filePath: "/test/cards/major.16.heic")

  private static let gradient = [
    DeckTint(red: 0x1B, green: 0x10, blue: 0x30),
    DeckTint(red: 0x3B, green: 0x2A, blue: 0x7A),
  ]

  /// A one-pixel image, as a decode would give.
  private static func image() throws -> CGImage {
    let context = try #require(CGContext(
      data: nil,
      width: 1,
      height: 1,
      bitsPerComponent: 8,
      bytesPerRow: 4,
      space: CGColorSpaceCreateDeviceRGB(),
      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue,
    ))
    return try #require(context.makeImage())
  }

  /// The pixels `view` draws in a 30 by 50 point frame.
  private static func pixels(_ view: some View) throws -> Data {
    let renderer = ImageRenderer(content: view.frame(width: 30, height: 50))
    let image = try #require(renderer.cgImage)
    return try #require(image.dataProvider?.data as Data?)
  }
}
