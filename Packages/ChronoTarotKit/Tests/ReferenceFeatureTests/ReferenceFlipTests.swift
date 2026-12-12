import DesignSystem
import TarotCore
import Testing
@testable import ReferenceFeature

/// Reference's card detail flips between upright and reversed (FR-REF-4):
/// the art turns, the matching meaning comes first, and both are always
/// shown, whatever the reversals setting (ADR-0003). Every card opens
/// upright (assumed default on #33, which the owner may revise).
@MainActor
struct ReferenceFlipTests {
  // MARK: Internal

  @Test
  func `a card opens upright, with the upright meaning first`() async throws {
    let model = try await ReferenceModels.loaded()
    let position = try Self.position("cups.02")
    model.open(position)
    #expect(model.orientation(of: position) == .upright)
    let detail = try #require(model.detail(for: position))
    #expect(detail.orientation == .upright)
    #expect(!detail.isReversed)
    #expect(detail.meanings.map(\.orientation) == [.upright, .reversed])
  }

  @Test
  func `flip turns the detail reversed, and flipping again turns it back`() async throws {
    let model = try await ReferenceModels.loaded()
    let position = try Self.position("cups.02")
    model.open(position)
    model.flip(position)
    #expect(model.orientation(of: position) == .reversed)
    model.flip(position)
    #expect(model.orientation(of: position) == .upright)
  }

  @Test
  func `reversed detail lists the reversed meaning first, with its keywords, and the upright second`() async throws {
    let model = try await ReferenceModels.loaded()
    let position = try Self.position("cups.02")
    model.open(position)
    model.flip(position)
    let detail = try #require(model.detail(for: position))
    #expect(detail.orientation == .reversed)
    #expect(detail.isReversed)
    #expect(detail.meanings.map(\.orientation) == [.reversed, .upright])
    #expect(detail.meanings.map(\.text) == [
      "Fixture reversed meaning for cups.02.",
      "Fixture upright meaning for cups.02.",
    ])
    #expect(detail.meanings.map(\.keywordLine) == [
      "imbalance · a broken promise · distance",
      "union · mutual regard · a fair exchange",
    ])
    #expect(detail.meanings.map(\.identifier) == [
      "reference.detail.meaning.reversed",
      "reference.detail.meaning.upright",
    ])
  }

  @Test(arguments: [0, 1])
  func `both meanings are always shown, whichever way up`(flips: Int) async throws {
    let model = try await ReferenceModels.loaded()
    let position = try Self.position("major.08")
    model.open(position)
    for _ in 0 ..< flips {
      model.flip(position)
    }
    let detail = try #require(model.detail(for: position))
    #expect(detail.meanings.count == 2)
    #expect(Set(detail.meanings.map(\.orientation)) == Set(Orientation.allCases))
  }

  @Test
  func `opening another card after a flip starts it upright`() async throws {
    let model = try await ReferenceModels.loaded()
    let first = try Self.position("cups.02")
    let second = try Self.position("cups.03")
    model.open(first)
    model.flip(first)
    model.path.removeLast()
    model.open(second)
    #expect(model.orientation(of: second) == .upright)
  }

  @Test
  func `opening the same card again after going back starts it upright`() async throws {
    let model = try await ReferenceModels.loaded()
    let position = try Self.position("cups.02")
    model.open(position)
    model.flip(position)
    model.path.removeLast()
    model.open(position)
    #expect(model.orientation(of: position) == .upright)
  }

  @Test
  func `a second tap on the card already open keeps the way it lies`() async throws {
    let model = try await ReferenceModels.loaded()
    let position = try Self.position("cups.02")
    model.open(position)
    model.flip(position)
    model.open(position)
    #expect(model.orientation(of: position) == .reversed, "a tap that lands late must not undo the flip")
    #expect(model.path == [.card(position)])
  }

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

  @Test
  func `the heading reads the name and the orientation, with no deck`() async throws {
    let model = try await ReferenceModels.loaded()
    let position = try Self.position("cups.02")
    model.open(position)
    model.flip(position)
    let detail = try #require(model.detail(for: position))
    // The catalog's English format, given explicitly: the host's bundle
    // holds the catalog uncompiled, where the format would be its key.
    #expect(detail.accessibilityLabel(format: "%1$@, %2$@") == "\(detail.name), \(ReferenceCopy.reversed.string)")
    #expect(detail.accessibilityLabel(format: "%2$@: %1$@") == "\(ReferenceCopy.reversed.string): \(detail.name)")
    #expect(detail.accessibilityLabel == detail.accessibilityLabel(format: ReferenceCopy.cardLabel.string))
  }

  @Test
  func `each orientation is named in words`() async throws {
    let model = try await ReferenceModels.loaded()
    let position = try Self.position("cups.02")
    model.open(position)
    #expect(try #require(model.detail(for: position)).orientationCopy == .upright)
    model.flip(position)
    #expect(try #require(model.detail(for: position)).orientationCopy == .reversed)
  }

  @Test
  func `the detail view turns the art only when reversed, and its Flip control flips the model`() async throws {
    let model = try await ReferenceModels.loaded()
    let position = try Self.position("cups.02")
    model.open(position)
    let upright = try ReferenceCardDetailView(
      detail: #require(model.detail(for: position)),
      flip: { model.flip(position) },
    )
    #expect(!upright.face.isReversed)
    _ = upright.body
    upright.flip()
    #expect(model.orientation(of: position) == .reversed)
    let reversed = try ReferenceCardDetailView(
      detail: #require(model.detail(for: position)),
      flip: { model.flip(position) },
    )
    #expect(reversed.face.isReversed)
    _ = reversed.body
  }

  @Test
  func `the card's page flips the model's card`() async throws {
    let model = try await ReferenceModels.loaded()
    let position = try Self.position("cups.02")
    model.open(position)
    let page = try #require(ReferenceView(model: model).detailView(for: position))
    page.flip()
    #expect(model.orientation(of: position) == .reversed)
  }

  // MARK: Private

  private static func position(_ raw: String) throws -> CardPosition {
    try #require(CardPosition(rawValue: raw))
  }
}
