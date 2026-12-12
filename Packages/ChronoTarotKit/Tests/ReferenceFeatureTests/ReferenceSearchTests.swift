import DeckLibrary
import Foundation
import TarotCore
import Testing
import TestSupport
@testable import ReferenceFeature

/// Reference's search over the fixture deck (FR-REF-5): the results follow
/// the query as it changes, each names its card's group and carries its
/// thumbnail, and a result opens the card through the model's one way of
/// opening a card.
@MainActor
struct ReferenceSearchTests {
  @Test
  func `the results follow the query as it changes, with nothing to submit`() async throws {
    let model = try await ReferenceModels.loaded()
    model.query = "XV"
    #expect(model.results.map(\.position.rawValue) == ["major.15"])
    model.query = "XVI"
    #expect(model.results.map(\.position.rawValue) == ["major.16"])
    model.query = "la force"
    #expect(model.results.first?.position.rawValue == "major.08")
  }

  @Test(arguments: ["", " ", "  \n\t"])
  func `a blank query is not a search and finds nothing`(query: String) async throws {
    let model = try await ReferenceModels.loaded()
    model.query = query
    #expect(!model.isSearching)
    #expect(model.results.isEmpty)
  }

  @Test
  func `a query that matches nothing is still a search, with no results`() async throws {
    let model = try await ReferenceModels.loaded()
    model.query = "zzzz"
    #expect(model.isSearching)
    #expect(model.results.isEmpty)
  }

  @Test
  func `before the deck is read a query finds nothing, and reads no deck`() throws {
    let model = try ReferenceModels.fixture()
    model.query = "XVI"
    #expect(model.isSearching)
    #expect(model.results.isEmpty)
    #expect(model.status == .loading)
  }

  @Test
  func `a result names its group in the deck's words and carries its thumbnail`() async throws {
    let model = try await ReferenceModels.loaded()
    model.query = "3"
    let results = model.results
    #expect(results.map(\.position.rawValue) == ["major.03", "wands.03", "cups.03", "swords.03", "pentacles.03"])
    #expect(results.map(\.groupName) == ["Arcanes majeurs", "Bâtons", "Coupes", "Épées", "Deniers"])
    let swords = try #require(results.first { $0.position.rawValue == "swords.03" })
    #expect(swords.name == "Title swords.03")
    #expect(swords.thumbnailURL.pathComponents.suffix(2) == ["thumbs", "swords.03.heic"])
    #expect(swords.aspectRatio == 11.0 / 19.0)
    #expect(swords.identifier == "reference.search.result.swords.03")
    #expect(swords.id == swords.position)
    #expect(swords.accessibilityLabel(format: "%1$@, %2$@") == "Title swords.03, Épées")
  }

  @Test
  func `a result opens its card's detail, upright, through the model`() async throws {
    let model = try await ReferenceModels.loaded()
    model.query = "XVI"
    let result = try #require(model.results.first)
    model.flip()
    let row = ReferenceSearchResultRow(result: result) { model.open($0) }
    row.activate()
    #expect(model.path == [.card(result.position)])
    #expect(model.orientation == .upright)
    #expect(model.query == "XVI", "going back returns to the same results")
    row.activate()
    #expect(model.path == [.card(result.position)], "a second tap does not stack the card twice")
  }

  @Test
  func `the first page lists the groups, or while searching the results or that none match`() async throws {
    let model = try await ReferenceModels.loaded()
    let view = ReferenceView(model: model)
    _ = view.readyPage
    model.query = "XVI"
    _ = view.readyPage
    _ = ReferenceSearchResults(results: model.results) { model.open($0) }.body
    let result = try #require(model.results.first)
    _ = ReferenceSearchResultRow(result: result) { model.open($0) }.body
    model.query = "zzzz"
    _ = view.readyPage
    _ = ReferenceSearchResults(results: model.results) { model.open($0) }.body
    #expect(model.path.isEmpty, "laying out the results opens nothing")
  }
}
