import DeckLibrary
import Settings
import TarotCore
import Testing
import TestSupport
@testable import ReferenceFeature

/// The cards Reference shows as recently viewed (FR-REF-6): recorded each
/// time a card's detail opens, shown in the active deck's names, and kept in
/// the settings store between launches, never in the journal (FR-REF-7).
@MainActor
struct ReferenceRecentsTests {
  // MARK: Internal

  @Test
  func `opening a card's detail records it, most recent first`() async throws {
    let model = try await ReferenceModels.loaded()
    model.open(.major)
    try model.open(Self.position("major.13"))
    model.path = []
    try model.open(Self.position("major.17"))
    model.path = []
    try model.open(Self.position("major.13"))
    #expect(try model.recents.positions == Self.positions("major.13", "major.17"))
  }

  @Test
  func `a second tap on the card already open records nothing more`() async throws {
    let model = try await ReferenceModels.loaded()
    try model.open(Self.position("cups.02"))
    let recorded = model.recents
    try model.open(Self.position("cups.02"))
    #expect(model.recents == recorded)
    #expect(model.path.count == 1)
  }

  @Test
  func `a tap refused because its card is already on top records nothing`() async throws {
    let model = try await ReferenceModels.loaded()
    let position = try Self.position("cups.02")
    // The stack's binding can leave the card on top without the model
    // having opened it; the refused push must not record it either.
    model.path = [.card(position)]
    model.open(position)
    #expect(model.recents.positions.isEmpty)
    #expect(model.path == [.card(position)])
  }

  @Test
  func `a search result and a recent row record the card they open, as a group's row does`() async throws {
    let model = try await ReferenceModels.loaded()
    model.query = "XVI"
    let result = try #require(model.results.first)
    model.open(result.position)
    model.query = ""
    model.path = []
    try model.open(Self.position("cups.02"))
    model.path = []
    let recent = try #require(model.recentRows.last)
    model.open(recent.position)
    #expect(try model.recents.positions == [result.position, Self.position("cups.02")])
    #expect(model.path == [.card(result.position)])
  }

  @Test
  func `recent rows name each card as the active deck does, with its thumbnail`() async throws {
    let store = InMemorySettingsStore(lists: [.recentCards: ["major.08", "cups.02"]])
    let model = try await ReferenceModels.loaded(recents: store)
    let strength = try #require(model.rows(in: .major).first { $0.position.rawValue == "major.08" })
    let cups = try #require(model.rows(in: .cups).first { $0.position.rawValue == "cups.02" })
    #expect(model.recentRows == [strength, cups])
    #expect(strength.name == "La Force", "a stored identifier is shown in the deck's name, never raw")
  }

  @Test
  func `nothing stored and nothing viewed shows no recent rows`() async throws {
    let model = try await ReferenceModels.loaded()
    #expect(model.recentRows.isEmpty)
  }

  @Test
  func `recent rows wait for the deck`() throws {
    let model = try ReferenceModels.fixture()
    try model.open(Self.position("cups.02"))
    #expect(model.recentRows.isEmpty)
  }

  @Test
  func `a card viewed is saved, and a model over the same store shows it after a relaunch`() async throws {
    let store = InMemorySettingsStore(lists: [.recentCards: ["major.17"]])
    let model = try await ReferenceModels.loaded(recents: store)
    try model.open(Self.position("cups.02"))
    await model.saveRecents()
    #expect(await store.list(.recentCards) == ["cups.02", "major.17"])
    let relaunched = try await ReferenceModels.loaded(recents: store)
    #expect(try relaunched.recents.positions == Self.positions("cups.02", "major.17"))
  }

  @Test
  func `a save before any card is viewed writes nothing, so the stored cards are kept as they were`() async throws {
    let stored = ["major.17", "major.22", "major.17"]
    let store = InMemorySettingsStore(lists: [.recentCards: stored])
    let model = try await ReferenceModels.loaded(recents: store)
    await model.saveRecents()
    #expect(await store.list(.recentCards) == stored)
  }

  @Test
  func `a save before the stored cards are read writes nothing, so they are not lost`() async throws {
    let store = InMemorySettingsStore(lists: [.recentCards: ["major.17"]])
    let model = try ReferenceModels.fixture(recents: store)
    try model.open(Self.position("cups.02"))
    await model.saveRecents()
    #expect(await store.list(.recentCards) == ["major.17"])
    await model.load()
    #expect(try model.recents.positions == Self.positions("cups.02", "major.17"))
    await model.saveRecents()
    #expect(await store.list(.recentCards) == ["cups.02", "major.17"])
  }

  @Test
  func `the stored cards are read once, not again on a Retry`() async throws {
    let store = InMemorySettingsStore(lists: [.recentCards: ["major.17"]])
    let model = try ReferenceModel(library: DeckLibrary(source: FailFirstDeckSource()), recents: store)
    await model.load()
    #expect(model.status == .failed)
    #expect(try model.recents.positions == Self.positions("major.17"))
    await store.set(.recentCards, to: ["cups.02"])
    model.requestRetry()
    await model.load()
    #expect(model.status == .ready)
    #expect(try model.recents.positions == Self.positions("major.17"))
  }

  @Test
  func `detail shows both meanings even when the reversals setting is on`() async throws {
    // Reference is handed only the list store, so the switch cannot reach it
    // (ADR-0003, docs/adr/0022).
    let model = try await ReferenceModels.loaded(recents: InMemorySettingsStore(on: [.reversals]))
    let position = try Self.position("cups.02")
    model.open(position)
    let detail = try #require(model.detail(for: position))
    #expect(detail.orientation == .upright)
    #expect(detail.meanings.map(\.orientation) == [.upright, .reversed])
  }

  @Test
  func `the first page lays out the recent cards with the groups, and a recent row opens its card`() async throws {
    let store = InMemorySettingsStore(lists: [.recentCards: ["cups.02"]])
    let model = try await ReferenceModels.loaded(recents: store)
    _ = ReferenceView(model: model).readyPage
    let section = ReferenceRecentsSection(rows: model.recentRows) { model.open($0) }
    _ = section.body
    #expect(section.rows.map(\.position.rawValue) == ["cups.02"])
    _ = ReferenceRecentsSection(rows: []) { model.open($0) }.body
    _ = ReferenceGroupList(
      recents: model.recentRows,
      groups: model.groups,
      lockedDecks: model.lockedDeckRows,
      openCard: { model.open($0) },
      openGroup: { model.open($0) },
      openLockedDeck: { model.open(lockedDeck: $0) },
    ).body
    let row = try #require(model.recentRows.first)
    let view = ReferenceCardRowView(row: row, identifier: ReferenceRecentsSection.identifier(for: row)) { position in
      model.open(position)
    }
    _ = view.body
    #expect(view.identifier == "reference.recent.cups.02")
    view.activate()
    #expect(model.path == [.card(row.position)])
  }

  // MARK: Private

  private static func position(_ raw: String) throws -> CardPosition {
    try #require(CardPosition(rawValue: raw))
  }

  private static func positions(_ raws: String...) throws -> [CardPosition] {
    try raws.map(position)
  }
}
