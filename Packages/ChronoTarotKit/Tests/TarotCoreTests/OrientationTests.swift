import Testing
@testable import TarotCore

/// A card turned over lies the other way up (FR-REF-4).
struct OrientationTests {
  @Test(arguments: [
    (Orientation.upright, Orientation.reversed),
    (.reversed, .upright),
  ])
  func `flipping a card turns it the other way up`(orientation: Orientation, flipped: Orientation) {
    #expect(orientation.flipped == flipped)
  }

  @Test(arguments: Orientation.allCases)
  func `flipping twice returns the card to how it lay`(orientation: Orientation) {
    #expect(orientation.flipped.flipped == orientation)
    #expect(orientation.flipped != orientation)
  }
}
