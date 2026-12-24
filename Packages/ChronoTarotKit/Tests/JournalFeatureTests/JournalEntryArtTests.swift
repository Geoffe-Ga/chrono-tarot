import DeckLibrary
import DesignSystem
import Foundation
import Journal
import TarotCore
import Testing
import TestSupport
@testable import JournalFeature

/// Entry detail finds its card's art through the deck lookup, once, while
/// the detail is open (FR-JRN-3, docs/adr/0025): the card's full image in
/// the deck's colours when the deck is found, and a plain placeholder when
/// it is not (FR-JRN-10). Art that answers after its detail closed changes
/// nothing (ARCH-8).
@MainActor
struct JournalEntryArtTests {
  // MARK: Internal

  @Test
  func `detail's art is being found until it is looked up`() async throws {
    let model = try await Self.model(holding: [Self.fool])
    model.open(Self.fool)
    let detail = try #require(model.detail(for: Self.fool.id, locale: Self.posix))
    #expect(detail.art == .finding)
  }

  /// FR-JRN-10, deck resolves: the card's full image, never its thumbnail,
  /// at the deck's aspect ratio, with the deck's gradient to fill the
  /// placeholder if the image cannot be decoded, as the fixture's empty
  /// files cannot.
  @Test
  func `an entry whose deck is found shows its card's image, with the deck's colours behind it`() async throws {
    let model = try await Self.model(holding: [Self.tower])
    model.open(Self.tower)
    await model.findArt(forDetail: Self.tower.id)

    let detail = try #require(model.detail(for: Self.tower.id, locale: Self.posix))
    guard case let .found(art) = detail.art else {
      Issue.record("the art should be found, not \(detail.art)")
      return
    }

    let url = try #require(art.imageURL)
    #expect(url.pathComponents.suffix(3) == ["fixture-deck", "cards", "\(Self.tower.position.rawValue).heic"])
    #expect(art.aspectRatio == 11.0 / 19.0)
    #expect(art.isReversed, "The Tower was drawn reversed")
    #expect(art.tint == Self.fixtureGradient)
    #expect(art.unavailableLabel == nil)
  }

  /// The placeholder stands in the deck's own proportions once the rows'
  /// art has found the deck, so the art does not change shape when it
  /// arrives (re: #190). An entry whose deck is not known keeps a tall
  /// card's proportions.
  @Test
  func `a placeholder takes its deck's proportions when the deck is known`() async throws {
    let gone = JournalEntry.fixture(id: SequentialIDs.id(9), deckID: "gone")
    let model = try await JournalModel(
      store: JournalModels.store(holding: [Self.tower, gone]),
      decks: DeckLibrary(source: FixtureDeckSource(packs: [Self.squarePack()])),
      calendar: JournalModels.london(),
    )
    await model.load(findingArt: false)
    let unknown = try #require(model.detail(for: Self.tower.id, locale: Self.posix))
    #expect(unknown.cardDetailArt(unavailableLabel: "").aspectRatio == 11.0 / 19.0, "no deck has been read yet")
    await model.load()
    model.open(Self.tower)
    let finding = try #require(model.detail(for: Self.tower.id, locale: Self.posix))
    #expect(finding.art == .finding)
    #expect(finding.cardDetailArt(unavailableLabel: "").aspectRatio == 1)
    await model.findArt(forDetail: Self.tower.id)
    let found = try #require(model.detail(for: Self.tower.id, locale: Self.posix))
    #expect(found.art != .finding)
    #expect(found.cardDetailArt(unavailableLabel: "").aspectRatio == 1, "the art arrives in the same shape")
    let missing = try #require(model.detail(for: gone.id, locale: Self.posix))
    #expect(missing.cardDetailArt(unavailableLabel: "").aspectRatio == 11.0 / 19.0)
  }

  @Test
  func `an upright entry's found art lies upright`() async throws {
    let upright = JournalEntry.fixture(id: SequentialIDs.id(3), orientation: .upright)
    let model = try await Self.model(holding: [upright])
    model.open(upright)
    await model.findArt(forDetail: upright.id)
    let detail = try #require(model.detail(for: upright.id, locale: Self.posix))
    guard case let .found(art) = detail.art else {
      Issue.record("the art should be found, not \(detail.art)")
      return
    }

    #expect(!art.isReversed)
  }

  /// FR-JRN-10, IAP-4: an entry whose deck cannot be found keeps all its
  /// words, and its art is a plain placeholder: no colours are known.
  @Test
  func `an entry whose deck is gone keeps its words over a plain placeholder`() async throws {
    let gone = JournalEntry.fixture(
      id: SequentialIDs.id(9),
      cardTitle: "The Tower",
      deckName: "Gone Deck",
      deckID: "gone",
    )
    let model = try await Self.model(holding: [gone])
    model.open(gone)
    await model.findArt(forDetail: gone.id)

    let detail = try #require(model.detail(for: gone.id, locale: Self.posix))
    #expect(detail.art == .missing)
    #expect(detail.entry.cardTitle == "The Tower")
    #expect(detail.entry.deckName == "Gone Deck")
    #expect(detail.entry.meaning == "The meaning of The Tower.")
  }

  @Test
  func `art is looked up once for an open entry`() async throws {
    let decks = try CountingDeckLookup(library: JournalModels.library())
    let model = try await JournalModel(
      store: JournalModels.store(holding: [Self.tower]),
      decks: decks,
      calendar: JournalModels.london(),
    )
    await model.load(findingArt: false)
    model.open(Self.tower)
    await model.findArt(forDetail: Self.tower.id)
    await model.findArt(forDetail: Self.tower.id)
    #expect(await decks.deckRequests == ["fixture-deck": 1])
    #expect(await decks.imageURLRequests == 1)
  }

  @Test
  func `no art is looked up for an entry that is not open or not loaded`() async throws {
    let decks = try CountingDeckLookup(library: JournalModels.library())
    let model = try await JournalModel(
      store: JournalModels.store(holding: [Self.tower]),
      decks: decks,
      calendar: JournalModels.london(),
    )
    await model.load(findingArt: false)
    await model.findArt(forDetail: Self.tower.id)
    model.path = [.entry(Self.fool.id)]
    await model.findArt(forDetail: Self.fool.id)
    #expect(await decks.deckRequests.isEmpty)
  }

  /// ARCH-8: art that answers after its detail was closed changes nothing,
  /// and is looked up again if the entry is opened again.
  @Test(.timeLimit(.minutes(1)))
  func `art that answers after its detail was closed is dropped`() async throws {
    let decks = try GatedDeckLookup(library: JournalModels.library())
    let model = try await JournalModel(
      store: JournalModels.store(holding: [Self.tower]),
      decks: decks,
      calendar: JournalModels.london(),
    )
    await model.load(findingArt: false)
    model.open(Self.tower)
    await withTaskGroup(of: Void.self) { group in
      group.addTask { await model.findArt(forDetail: Self.tower.id) }
      while await !decks.isHeld, !Task.isCancelled {
        await Task.yield()
      }
      model.path = []
      await decks.release()
    }
    model.open(Self.tower)
    let detail = try #require(model.detail(for: Self.tower.id, locale: Self.posix))
    #expect(detail.art == .finding)
  }

  @Test(.timeLimit(.minutes(1)))
  func `art whose task was cancelled is dropped`() async throws {
    let decks = try GatedDeckLookup(library: JournalModels.library())
    let model = try await JournalModel(
      store: JournalModels.store(holding: [Self.tower]),
      decks: decks,
      calendar: JournalModels.london(),
    )
    await model.load(findingArt: false)
    model.open(Self.tower)
    await withTaskGroup(of: Void.self) { group in
      group.addTask { await model.findArt(forDetail: Self.tower.id) }
      while await !decks.isHeld, !Task.isCancelled {
        await Task.yield()
      }
      // As SwiftUI cancels detail's task when the page goes away.
      group.cancelAll()
      await decks.release()
    }
    let detail = try #require(model.detail(for: Self.tower.id, locale: Self.posix))
    #expect(detail.art == .finding)
  }

  /// Closing detail forgets its art, so the model keeps art only for the
  /// pages on the path.
  @Test
  func `closing detail forgets its art`() async throws {
    let model = try await Self.model(holding: [Self.tower])
    model.open(Self.tower)
    await model.findArt(forDetail: Self.tower.id)
    model.path = []
    model.open(Self.tower)
    let detail = try #require(model.detail(for: Self.tower.id, locale: Self.posix))
    #expect(detail.art == .finding)
  }

  // MARK: Private

  /// A locale whose formats do not change between releases.
  private static let posix = Locale(identifier: "en_US_POSIX")

  /// The fixture deck's gradient, `#1B1030`, `#2A1B5E`, `#3B2A7A`.
  private static let fixtureGradient = [
    DeckTint(red: 0x1B, green: 0x10, blue: 0x30),
    DeckTint(red: 0x2A, green: 0x1B, blue: 0x5E),
    DeckTint(red: 0x3B, green: 0x2A, blue: 0x7A),
  ]

  private static let fool = JournalEntry.fixture(
    id: SequentialIDs.id(1),
    position: CardPosition.allCases[0],
    cardTitle: "The Fool",
    drawnAt: Date(timeIntervalSince1970: 1_800_000_000),
  )
  private static let tower = JournalEntry.fixture(
    id: SequentialIDs.id(2),
    position: CardPosition.allCases[16],
    orientation: .reversed,
    cardTitle: "The Tower",
    drawnAt: Date(timeIntervalSince1970: 1_800_000_060),
  )

  /// The fixture pack with square art in place of its 11 by 19.
  private static func squarePack() throws -> DeckPack {
    let pack = try FixtureDeckSource.pack("fixture-deck")
    var manifest = try #require(JSONSerialization.jsonObject(with: pack.manifest) as? [String: Any])
    manifest["aspectRatio"] = [1, 1]
    return try DeckPack(
      directory: pack.directory,
      manifest: JSONSerialization.data(withJSONObject: manifest),
      baseText: pack.baseText,
      files: pack.files,
    )
  }

  /// A loaded model over a journal holding `entries`.
  private static func model(holding entries: [JournalEntry]) async throws -> JournalModel {
    let model = try await JournalModels.model(JournalModels.store(holding: entries))
    await model.load()
    return model
  }
}
