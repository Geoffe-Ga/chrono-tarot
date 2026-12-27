import Foundation
import Settings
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
    #expect(detail.meanings.map(\.keywords) == [
      ["union", "mutual regard", "a fair exchange"],
      ["imbalance", "a broken promise", "distance"],
    ])
    #expect(detail.meanings.map(\.heading) == [.upright, .reversed])
    #expect(detail.meanings.map(\.identifier) == [
      "reference.detail.meaning.upright",
      "reference.detail.meaning.reversed",
    ])
    #expect(detail.imageURL.pathComponents.suffix(2) == ["cards", "cups.02.heic"])
    #expect(detail.aspectRatio == 11.0 / 19.0)
  }

  /// SPEC 8.5: an untitled card shows its numeral, and VoiceOver reads its
  /// position's name in detail's heading (#153).
  @Test
  func `an untitled card goes by its numeral`() async throws {
    let model = try await ReferenceModels.loaded()
    let detail = try #require(try model.detail(for: Self.position("major.13")))
    #expect(detail.name == "XIII")
    #expect(detail.spokenName == "Title major.13")
    #expect(detail.accessibilityLabel(format: "%1$@, %2$@") == "Title major.13, \(ReferenceCopy.upright.string)")
    #expect(!detail.accessibilityLabel.contains("XIII"))
  }

  /// SPEC 8.5 in every list that names a card: a group's rows, the recent
  /// cards and the search results show the numeral and read the position's
  /// name (#153).
  @Test
  func `an untitled card's rows show its numeral and read its position's name`() async throws {
    let store = InMemorySettingsStore(lists: [.recentCards: ["major.13"]])
    let model = try await ReferenceModels.loaded(recents: store)
    let death = try Self.position("major.13")
    let row = try #require(model.rows(in: .major).first { $0.position == death })
    #expect(row.name == "XIII")
    #expect(row.spokenName == "Title major.13")
    #expect(model.recentRows == [row])
    model.query = "XIII"
    let result = try #require(model.results.first)
    #expect(result.position == death)
    #expect(result.name == "XIII")
    #expect(result.spokenName == "Title major.13")
    #expect(result.accessibilityLabel(format: "%1$@, %2$@") == "Title major.13, Arcanes majeurs")
  }

  @Test
  func `a titled card's rows read the title they show`() async throws {
    let model = try await ReferenceModels.loaded()
    let strength = try #require(model.rows(in: .major).first { $0.position.rawValue == "major.08" })
    #expect(strength.spokenName == "La Force")
    let detail = try #require(try model.detail(for: Self.position("major.08")))
    #expect(detail.spokenName == "La Force")
  }

  /// A card row has no label of its own to build: the view reads the row's
  /// spoken name, not the name it shows (#153).
  @Test
  func `a card row and detail's heading read the spoken name to VoiceOver`() throws {
    let sources = "Packages/ChronoTarotKit/Sources/ReferenceFeature"
    let row = try Repository.sourceLines("\(sources)/ReferenceCardRowView.swift")
    #expect(row.contains(".accessibilityLabel(Text(verbatim: row.spokenName))"))
    let result = try Repository.sourceLines("\(sources)/ReferenceSearchResultRow.swift")
    #expect(result.contains(".accessibilityLabel(Text(verbatim: result.accessibilityLabel))"))
    let detail = try Repository.sourceLines("\(sources)/ReferenceCardDetailView.swift")
    let heading = ("Text(verbatim: detail.name)", ".accessibilityLabel(Text(verbatim: detail.accessibilityLabel))")
    #expect(zip(detail, detail.dropFirst()).contains { $0 == heading }, "the heading must read its label")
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
  func `opening the page already on top pushes nothing`() async throws {
    let model = try await ReferenceModels.loaded()
    let card = try Self.position("cups.02")
    model.open(.cups)
    model.open(.cups)
    model.open(card)
    model.open(card)
    #expect(model.path == [.group(.cups), .card(card)], "a second tap must not stack the same page twice")
  }

  @Test
  func `a meaning shows its keywords below its text only when it has keywords`() throws {
    func height(_ keywords: [String]) throws -> Double {
      let section = ReferenceMeaningSection(meaning: ReferenceMeaning(
        orientation: .upright,
        text: "A meaning.",
        keywords: keywords,
      ))
      return try #require(Rendered.size(of: section, width: 200)).height
    }
    let bare = try height([])
    #expect(bare > 0, "a meaning with no keywords still shows its heading and text")
    #expect(try height(["one"]) > bare, "keywords add their chips below the text")
  }

  // MARK: Private

  private static func position(_ raw: String) throws -> CardPosition {
    try #require(CardPosition(rawValue: raw))
  }
}
