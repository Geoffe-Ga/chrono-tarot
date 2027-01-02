import DesignSystem
import Foundation
import Settings
import SwiftUI
import Testing
import TestSupport
@testable import DrawFeature

/// The drawn card as it is put on screen, drawn rather than built: an empty
/// space for the orb to morph into, then the card, with whatever has to be
/// said over it. The space and the card are one size throughout, so nothing
/// jumps as one becomes the other or as a notice comes and goes.
@MainActor
struct RevealedCardViewTests {
  // MARK: Internal

  @Test
  func `the card is as high as the screen offers, and one size from the morph to the hint`() async throws {
    let model = try DrawModels.fixture(turnClock: InterruptedClock())
    await model.draw()
    try #require(model.phase == .morphing)
    let aspectRatio = try #require(model.revealedCard).aspectRatio
    let morphing = try #require(Rendered.size(of: Self.view(of: model), width: Self.width, height: Self.height))
    #expect(Double(morphing.height) == Self.height)
    #expect(abs(Double(morphing.width) - Self.height * aspectRatio) <= 1)
    await model.finishReveal()
    try #require(model.phase == .revealing)
    #expect(try Rendered.size(of: Self.view(of: model), width: Self.width, height: Self.height) == morphing)
    await model.finishReveal()
    #expect(try Rendered.size(of: Self.view(of: model), width: Self.width, height: Self.height) == morphing)
    model.hint.offer()
    try #require(model.showsScrollHint)
    let hinting = try Self.view(of: model, showsNotSaved: true)
    #expect(Rendered.size(of: hinting, width: Self.width, height: Self.height) == morphing)
  }

  /// The stage draws the outline the orb morphs into, so the card's own view
  /// must leave the space clear until the turn begins.
  @Test
  func `while the orb morphs the card is an empty space, and then a card`() async throws {
    let model = try DrawModels.fixture(turnClock: InterruptedClock())
    await model.draw()
    try #require(model.phase == .morphing)
    let behind = Rendered.middleColor(of: Self.ground)
    #expect(!behind.isEmpty)
    let space = try Self.view(of: model).background(Self.ground)
    #expect(Rendered.middleColor(of: space, width: Self.width, height: Self.height) == behind)
    await model.finishReveal()
    try #require(model.phase == .revealing)
    let card = try Self.view(of: model).background(Self.ground)
    #expect(Rendered.middleColor(of: card, width: Self.width, height: Self.height) != behind)
  }

  /// Each is compared with the same card without it, which is drawn twice
  /// alike, so a difference is the notice's.
  @Test
  func `a revealed card draws the scroll hint and the not-saved line over it`() async throws {
    let model = try await Self.revealed(on: [.quickReveal])
    let bare = try Self.picture(of: Self.view(of: model))
    #expect(try Self.picture(of: Self.view(of: model)) == bare)
    let notSaved = try Self.picture(of: Self.view(of: model, showsNotSaved: true))
    #expect(notSaved != bare)
    model.hint.offer()
    let hinting = try Self.picture(of: Self.view(of: model))
    #expect(hinting != bare)
    #expect(hinting != notSaved)
    model.noteTapBesideCard()
    #expect(try Self.picture(of: Self.view(of: model)) == bare, "a touch takes the hint away")
  }

  /// At the accessibility sizes "Reversed" stands above the info button,
  /// with room beside it or without (#130). At each text size the card is
  /// compared with the same card under an overlay given its foot by hand, so
  /// the test holds on the watch, which scales the text, as on the Mac, which
  /// does not.
  @Test(arguments: [
    (DynamicTypeSize.large, CardFoot.beside, CardFoot.stacked),
    (.xLarge, .beside, .stacked),
    (.accessibility5, .stacked, .beside),
  ])
  func `the foot is laid out for the wearer's text size`(
    size: DynamicTypeSize,
    foot: CardFoot,
    other: CardFoot,
  ) async throws {
    let model = try DrawModels.fixture(settings: InMemorySettingsStore(on: [.reversals, .quickReveal]))
    _ = try await DrawModels.firstReversed(by: model)
    let drawn = try Self.picture(of: Self.view(of: model).dynamicTypeSize(size), side: Self.roomy)
    let right = try Self.picture(of: Self.card(of: model, foot: foot).dynamicTypeSize(size), side: Self.roomy)
    let wrong = try Self.picture(of: Self.card(of: model, foot: other).dynamicTypeSize(size), side: Self.roomy)
    #expect(drawn == right)
    #expect(drawn != wrong)
  }

  /// The hint is for a wearer who is looking, so the card says whether the app
  /// is at the front, from the moment it is on screen.
  @Test
  func `the card on screen tells the model whether the app is at the front`() async throws {
    let model = try await Self.revealed(on: [.quickReveal])
    _ = try Rendered.size(of: Self.view(of: model, scenePhase: .inactive), width: Self.width, height: Self.height)
    #expect(!model.hintWait.isWaiting)
    _ = try Rendered.size(of: Self.view(of: model), width: Self.width, height: Self.height)
    #expect(model.hintWait.isWaiting)
  }

  /// A swipe beside the card puts it away too, so the touches are taken over
  /// all the stage is offered, however narrow the card.
  @Test
  func `the card's touches cover the whole stage, not the card alone`() async throws {
    let model = try await Self.revealed(on: [.quickReveal])
    let card = try Self.view(of: model)
    let alone = try #require(Rendered.size(of: card, width: Self.width, height: Self.height))
    #expect(Double(alone.width) < Self.width, "there is room beside the card")
    let touched = card.modifier(CardTouches(model: model, isOn: true))
    let size = Rendered.size(of: touched, width: Self.width, height: Self.height)
    #expect(size == CGSize(width: Self.width, height: Self.height))
  }

  /// The finger stands beside the word, on one line, and not under or over it.
  @Test
  func `the scroll hint is a finger and the word, side by side`() throws {
    let label = try #require(Rendered.size(of: ScrollHintLabel()))
    let word = try #require(Rendered.size(of: DrawCopy.scrollHint.text))
    let finger = try #require(Rendered.size(of: Image(systemName: "hand.point.up.fill")))
    #expect(abs(Double(label.width) - Double(word.width + finger.width) - Spacing.small) <= 1)
    #expect(label.height < word.height + finger.height)
  }

  /// At the largest text the 40 mm watch's card is narrower than the word and
  /// the finger, and "Scro / ll" is not a word (#280).
  @Test
  func `the scroll hint stays whole on a card too narrow for it`() throws {
    let whole = try #require(Rendered.size(of: ScrollHintLabel()))
    let narrow = try #require(Rendered.size(of: ScrollHintLabel(), width: whole.width * 0.6))
    #expect(narrow == whole)
  }

  // MARK: Private

  /// The stage of a 46 mm watch, in points.
  private static let width = 192.0
  private static let height = 180.0

  /// A stage whose card is wide enough for "Reversed" beside the info button.
  private static let roomy = 400.0

  /// An opaque colour behind the card, which no part of a card has.
  private static let ground = Palette.onDeck

  /// The revealed card's view over `model`, as DrawView makes it, with the app
  /// at the front unless told otherwise. Drawing it tells the model so, which begins the hint's wait
  /// again, so a test that wants the hint offers it just before.
  private static func view(
    of model: DrawModel,
    showsNotSaved: Bool = false,
    scenePhase: ScenePhase = .active,
  ) throws -> some View {
    try RevealedCardView(
      reveal: #require(RevealScreen(model: model)),
      showsNotSaved: showsNotSaved,
      answersDoubleTap: false,
      model: model,
    )
    .environment(\.scenePhase, scenePhase)
  }

  /// The card `model` shows, under an overlay whose foot is laid out as
  /// `foot` says.
  private static func card(of model: DrawModel, foot: CardFoot) throws -> some View {
    let reveal = try #require(RevealScreen(model: model))
    return RevealingCard(
      imageURL: reveal.card.imageURL,
      aspectRatio: reveal.card.aspectRatio,
      isReversed: reveal.isReversed,
      isSettled: reveal.isSettled,
    )
    .overlay {
      CardOverlay(reveal: reveal, showsNotSaved: false, foot: foot, showInfo: model.showInfo) { _ in
        // A picture is not pressed.
      }
    }
  }

  /// A model with a card face up, its settings `on`.
  private static func revealed(on settings: Set<Setting>) async throws -> DrawModel {
    let model = try DrawModels.fixture(settings: InMemorySettingsStore(on: settings))
    await model.draw()
    try #require(model.phase == .revealed)
    return model
  }

  /// The pixels `view` draws on the stage, or on a square one of `side`, over
  /// an opaque ground.
  private static func picture(of view: some View, side: Double? = nil) throws -> Data {
    let stage = view.frame(width: side ?? width, height: side ?? height)
    let renderer = ImageRenderer(content: stage.background(ground))
    let image = try #require(renderer.cgImage)
    return try #require(image.dataProvider?.data as Data?)
  }
}
