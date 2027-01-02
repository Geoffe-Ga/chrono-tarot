import DeckLibrary
import Settings
import SwiftUI
import TarotCore
import Testing
import TestSupport
@testable import ReferenceFeature

/// Every Reference view lays out in every state, so no layout path is left
/// unbuilt (QE-9), and every row opens what it shows through the model.
@MainActor
struct ReferenceViewTests {
  // MARK: Internal

  @Test
  func `the Reference page lays out loading, failed and ready`() async throws {
    let failing = try ReferenceModel(
      library: DeckLibrary(source: FixtureDeckSource.fixtures("invalid-blank-title")),
      recents: InMemorySettingsStore(),
    )
    _ = ReferenceView(model: failing).body
    _ = ReferenceView(model: failing).groupsPage
    await failing.load()
    #expect(failing.status == .failed)
    _ = ReferenceView(model: failing).groupsPage
    let model = try await ReferenceModels.loaded()
    _ = ReferenceView(model: model).body
    _ = ReferenceView(model: model).groupsPage
  }

  @Test
  func `each route lays out its page`() async throws {
    let model = try await ReferenceModels.loaded()
    let view = ReferenceView(model: model)
    _ = view.destination(for: .group(.major))
    _ = try view.destination(for: .card(Self.position("major.00")))
    _ = try view.destination(for: .card(Self.position("cups.02")))
  }

  @Test
  func `a group row opens its group, and a card row its card, through the model`() async throws {
    let model = try await ReferenceModels.loaded()
    let group = try #require(model.groups.first { $0.group == .wands })
    let groupRow = ReferenceGroupRow(group: group) { model.open($0) }
    _ = groupRow.body
    _ = ReferenceGroupList(
      recents: [],
      groups: model.groups,
      lockedDecks: model.lockedDeckRows,
      openCard: { model.open($0) },
      openGroup: { model.open($0) },
      openLockedDeck: { model.open(lockedDeck: $0) },
    ).body
    groupRow.activate()
    let row = try #require(model.rows(in: .wands).first)
    let cardRow = ReferenceCardRowView(row: row) { model.open($0) }
    _ = cardRow.body
    _ = ReferenceCardList(
      rows: model.rows(in: .wands),
      focus: .constant(nil),
      stepFeedback: 0,
    ) { model.open($0) }.body
    cardRow.activate()
    #expect(model.path == [.group(.wands), .card(row.position)])
  }

  @Test
  func `detail lays out a card with a numeral and one without`() async throws {
    let model = try await ReferenceModels.loaded()
    for raw in ["major.08", "cups.02"] {
      let detail = try #require(try model.detail(for: Self.position(raw)))
      _ = ReferenceCardDetailView(detail: detail, isArtOpen: .constant(false)) { model.flip(detail.position) }.body
      for meaning in detail.meanings {
        _ = ReferenceMeaningSection(meaning: meaning).body
      }
    }
  }

  /// Reference renders the detail page it shares with Draw, so the two
  /// never fork again (owner ruling 4 on #27), and its meanings are the
  /// shared meaning with chips.
  @Test
  func `detail renders the page Reference shares with Draw`() throws {
    let sources = "Packages/ChronoTarotKit/Sources/ReferenceFeature"
    let detail = try Repository.sourceLines("\(sources)/ReferenceCardDetailView.swift")
    let meaning = try Repository.sourceLines("\(sources)/ReferenceMeaningSection.swift")
    #expect(detail.contains("CardDetailPage(art: art, enlargement: enlargement) {"))
    #expect(!detail.contains { $0.contains("ScrollView") }, "the shared page does the scrolling")
    #expect(meaning.contains { $0.hasPrefix("CardMeaning(") })
  }

  @Test
  func `the loading and failure screens lay out, and Retry asks the model to load again`() async throws {
    let model = try ReferenceModel(
      library: DeckLibrary(source: FailFirstDeckSource()),
      recents: InMemorySettingsStore(),
    )
    _ = ReferenceLoadingView().body
    await model.load()
    let failed = ReferenceFailedView(retry: model.requestRetry)
    _ = failed.body
    failed.retry()
    #expect(model.status == .loading)
    #expect(model.loadAttempt == 1)
  }

  // MARK: Private

  private static func position(_ raw: String) throws -> CardPosition {
    try #require(CardPosition(rawValue: raw))
  }
}
