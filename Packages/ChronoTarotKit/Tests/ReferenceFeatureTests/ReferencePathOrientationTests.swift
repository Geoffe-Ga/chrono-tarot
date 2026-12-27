import TarotCore
import Testing
@testable import ReferenceFeature

/// Each card page on Reference's path lies its own way (FR-REF-4, re: #158):
/// flipping one page never turns another, even another copy of the same card
/// that fast taps stacked beneath it, and a page that leaves the path forgets
/// the way it lay.
@MainActor
struct ReferencePathOrientationTests {
  // MARK: Internal

  /// Two fast taps on different cards stack both (re: #158). Flipping the
  /// one on top, then going back, must not show the one beneath reversed.
  @Test
  func `flipping the top card of two stacked leaves the card beneath upright`() async throws {
    let model = try await ReferenceModels.loaded()
    let beneath = try Self.position("cups.02")
    let top = try Self.position("cups.03")
    model.open(.cups)
    model.open(beneath)
    model.open(top)
    #expect(model.path == [.group(.cups), .card(beneath), .card(top)])
    model.flip(top)
    #expect(model.orientation(of: top) == .reversed)
    #expect(model.orientation(of: beneath) == .upright, "only the card flipped turns")
    model.path.removeLast()
    #expect(model.orientation(of: beneath) == .upright)
    #expect(try #require(model.detail(for: beneath)).orientation == .upright)
  }

  /// Three fast taps, A then B then A, stack the same card twice (re: #158).
  /// Each copy lies its own way: flipping the top A leaves the A beneath
  /// upright, and going back to it finds it so.
  @Test
  func `flipping the top copy of a card stacked twice leaves the copy beneath as it lay`() async throws {
    let model = try await ReferenceModels.loaded()
    let card = try Self.position("cups.02")
    let between = try Self.position("cups.03")
    model.open(.cups)
    model.open(card)
    model.open(between)
    model.open(card)
    #expect(model.path == [.group(.cups), .card(card), .card(between), .card(card)])
    model.flip(card)
    #expect(model.orientation(of: card) == .reversed, "the copy on top turns")
    model.path.removeLast(2)
    #expect(model.orientation(of: card) == .upright, "the copy beneath was never flipped")
  }

  /// Opening a card again on top of a flipped copy of itself starts the new
  /// copy upright, and leaves the flipped copy beneath reversed (re: #158).
  @Test
  func `a card opened over a flipped copy of itself opens upright, and the copy keeps its flip`() async throws {
    let model = try await ReferenceModels.loaded()
    let card = try Self.position("cups.02")
    let between = try Self.position("cups.03")
    model.open(.cups)
    model.open(card)
    model.flip(card)
    model.open(between)
    model.open(card)
    #expect(model.orientation(of: card) == .upright, "the new copy opens upright")
    model.path.removeLast(2)
    #expect(model.orientation(of: card) == .reversed, "the copy beneath keeps its flip")
  }

  /// A write to the path that puts another card where a flipped one was, in
  /// one step, starts that card upright: the flip belonged to the page that
  /// went, not to its place on the path.
  @Test
  func `a card written over a flipped card's place on the path starts upright`() async throws {
    let model = try await ReferenceModels.loaded()
    let flipped = try Self.position("cups.02")
    let replacement = try Self.position("cups.03")
    model.open(.cups)
    model.open(flipped)
    model.flip(flipped)
    model.path = [.group(.cups), .card(replacement)]
    #expect(model.orientation(of: replacement) == .upright)
  }

  /// A card that is on no page of the path has nothing to turn.
  @Test
  func `flipping a card that is not on the path changes nothing`() async throws {
    let model = try await ReferenceModels.loaded()
    let position = try Self.position("cups.02")
    model.flip(position)
    model.open(position)
    #expect(model.orientation(of: position) == .upright)
  }

  /// Going back through the navigation stack's binding sets the path
  /// without calling the model (re: #158). The card left behind forgets the
  /// way it lay.
  @Test
  func `going back past a flipped card sets it upright again`() async throws {
    let model = try await ReferenceModels.loaded()
    let position = try Self.position("cups.02")
    model.open(.cups)
    model.open(position)
    model.flip(position)
    model.path = [.group(.cups)]
    #expect(model.orientation(of: position) == .upright)
  }

  @Test
  func `a card still on the stack keeps the way it lies when the page above it goes`() async throws {
    let model = try await ReferenceModels.loaded()
    let beneath = try Self.position("cups.02")
    let top = try Self.position("cups.03")
    model.open(beneath)
    model.flip(beneath)
    model.open(top)
    model.path.removeLast()
    #expect(model.orientation(of: beneath) == .reversed)
  }

  // MARK: Private

  private static func position(_ raw: String) throws -> CardPosition {
    try #require(CardPosition(rawValue: raw))
  }
}
