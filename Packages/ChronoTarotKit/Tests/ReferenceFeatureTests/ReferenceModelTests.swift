import DeckLibrary
import Foundation
import TarotCore
import Testing
import TestSupport
@testable import ReferenceFeature

/// Reference over the fixture deck: its groups, each group's cards in the
/// deck's order, a card's detail, the path through them, and the deck's load
/// (FR-REF-1, FR-REF-2, FR-REF-3).
@MainActor
struct ReferenceModelTests {
  // MARK: Internal

  @Test
  func `before it loads, Reference is loading and lists no groups`() throws {
    let model = try ReferenceModels.fixture()
    #expect(model.status == .loading)
    #expect(model.groups.isEmpty)
    #expect(model.rows(in: .major).isEmpty)
    #expect(try model.detail(for: Self.position("major.00")) == nil)
    #expect(model.groupName(.cups) == nil)
  }

  @Test
  func `the groups use the deck's own names and counts, in group order`() async throws {
    let model = try await ReferenceModels.loaded()
    #expect(model.status == .ready)
    #expect(model.groups.map(\.group) == CardGroup.allCases)
    #expect(model.groups.map(\.name) == ["Arcanes majeurs", "Bâtons", "Coupes", "Épées", "Deniers"])
    #expect(model.groups.map(\.count) == [22, 14, 14, 14, 14])
    #expect(model.groupName(.swords) == "Épées")
  }

  @Test
  func `a group lists its cards in the deck's running order`() async throws {
    let model = try await ReferenceModels.loaded()
    let majors = model.rows(in: .major)
    let positions = majors.map(\.position.rawValue)
    #expect(majors.count == 22)
    #expect(majors.first?.name == "Le Mat")
    let justice = try #require(positions.firstIndex(of: "major.11"))
    let strength = try #require(positions.firstIndex(of: "major.08"))
    #expect(justice < strength, "the fixture deck runs La Justice before La Force")
    #expect(majors[justice].name == "La Justice")
    #expect(model.rows(in: .cups).map(\.position.rawValue) == (1 ... 14).map { String(format: "cups.%02d", $0) })
  }

  @Test
  func `rows carry thumbnails, never full images`() async throws {
    let model = try await ReferenceModels.loaded()
    for group in CardGroup.allCases {
      for row in model.rows(in: group) {
        #expect(row.thumbnailURL.pathComponents.suffix(2) == ["thumbs", "\(row.position.rawValue).heic"])
        #expect(row.aspectRatio == 11.0 / 19.0)
        #expect(row.identifier == "reference.card.\(row.position.rawValue)")
      }
    }
  }

  @Test(arguments: [
    ("major.00", nil),
    ("major.08", "XI"),
    ("major.11", "VIII"),
    ("major.21", "XXI"),
    ("cups.02", nil),
  ] as [(String, String?)])
  func `detail shows the numeral the deck resolved`(raw: String, numeral: String?) async throws {
    let model = try await ReferenceModels.loaded()
    let detail = try #require(try model.detail(for: Self.position(raw)))
    #expect(detail.numeral == numeral)
  }

  @Test
  func `detail shows the group's name and both meanings with their keywords, upright first`() async throws {
    let model = try await ReferenceModels.loaded()
    let detail = try #require(try model.detail(for: Self.position("cups.02")))
    #expect(detail.groupName == "Coupes")
    #expect(detail.meanings.map(\.orientation) == [.upright, .reversed])
    #expect(detail.meanings.map(\.text) == [
      "Fixture upright meaning for cups.02.",
      "Fixture reversed meaning for cups.02.",
    ])
    #expect(detail.meanings.map(\.keywordLine) == [
      "union · mutual regard · a fair exchange",
      "imbalance · a broken promise · distance",
    ])
    #expect(detail.meanings.map(\.heading) == [.upright, .reversed])
    #expect(detail.meanings.map(\.identifier) == [
      "reference.detail.meaning.upright",
      "reference.detail.meaning.reversed",
    ])
    #expect(detail.imageURL.pathComponents.suffix(2) == ["cards", "cups.02.heic"])
    #expect(detail.aspectRatio == 11.0 / 19.0)
  }

  /// SPEC 8.5 asks VoiceOver to read an untitled card's position name, which
  /// TarotCore does not keep yet: until it does, the name is the numeral.
  @Test
  func `an untitled card goes by its numeral`() async throws {
    let model = try await ReferenceModels.loaded()
    let detail = try #require(try model.detail(for: Self.position("major.13")))
    #expect(detail.name == "XIII")
  }

  @Test
  func `opening a group then a card pushes both, and a shorter path goes back`() async throws {
    let model = try await ReferenceModels.loaded()
    let card = try Self.position("cups.02")
    model.open(.cups)
    model.open(card)
    #expect(model.path == [.group(.cups), .card(card)])
    // The stack's binding writes a shorter path for a system back.
    model.path.removeLast()
    #expect(model.path == [.group(.cups)])
    model.path = []
    #expect(model.path.isEmpty)
  }

  @Test
  func `a deck that fails to load shows the failure`() async throws {
    let model = try ReferenceModel(
      library: DeckLibrary(source: FixtureDeckSource.fixtures("invalid-blank-title")),
    )
    await model.load()
    #expect(model.status == .failed)
    #expect(model.groups.isEmpty)
  }

  @Test
  func `a Retry after a failure loads the deck`() async throws {
    let source = try FailFirstDeckSource()
    let model = ReferenceModel(library: DeckLibrary(source: source))
    await model.load()
    #expect(model.status == .failed)
    let attempt = model.loadAttempt
    model.requestRetry()
    #expect(model.status == .loading)
    #expect(model.loadAttempt == attempt + 1, "Retry changes the attempt the load task is keyed on")
    await model.load()
    #expect(model.status == .ready)
    #expect(model.groups.count == 5)
    #expect(await source.reads == 2)
  }

  @Test
  func `a Retry does nothing unless the deck failed`() async throws {
    let model = try ReferenceModels.fixture()
    model.requestRetry()
    #expect(model.loadAttempt == 0)
    await model.load()
    model.requestRetry()
    #expect(model.loadAttempt == 0)
    #expect(model.status == .ready)
  }

  @Test
  func `a second load once ready reads nothing`() async throws {
    let source = try CountingDeckSource(wrapping: FixtureDeckSource.fixtures("fixture-deck"))
    let browsing = CountingBrowsing(library: DeckLibrary(source: source))
    let model = ReferenceModel(library: browsing)
    await model.load()
    await model.load()
    #expect(model.status == .ready)
    #expect(await browsing.requests == 1)
    #expect(await source.loads == 1)
  }

  @Test
  func `a cancelled load changes nothing`() async throws {
    let browsing = try GatedBrowsing(succeeding: [true])
    let model = ReferenceModel(library: browsing)
    await withTaskGroup(of: Void.self) { group in
      group.addTask { await model.load() }
      while await browsing.heldCount < 1 {
        await Task.yield()
      }
      group.cancelAll()
      await browsing.release(0)
    }
    #expect(model.status == .loading)
    #expect(model.groups.isEmpty)
  }

  @Test
  func `an overtaken load changes nothing when it answers late`() async throws {
    let browsing = try GatedBrowsing(succeeding: [false, true])
    let model = ReferenceModel(library: browsing)
    await withTaskGroup(of: Void.self) { group in
      group.addTask { await model.load() }
      while await browsing.heldCount < 1 {
        await Task.yield()
      }
      group.addTask { await model.load() }
      while await browsing.heldCount < 2 {
        await Task.yield()
      }
      await browsing.release(1)
      await group.next()
      #expect(model.status == .ready)
      await browsing.release(0)
    }
    #expect(model.status == .ready, "the older load's failure must not replace the newer load's deck")
  }

  // MARK: Private

  private static func position(_ raw: String) throws -> CardPosition {
    try #require(CardPosition(rawValue: raw))
  }
}
