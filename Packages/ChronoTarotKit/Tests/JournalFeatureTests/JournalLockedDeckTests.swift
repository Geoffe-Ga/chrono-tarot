import DeckLibrary
import DeckStore
import DesignSystem
import Foundation
import Journal
import Settings
import TarotCore
import Testing
import TestSupport
@testable import JournalFeature

/// Entries drawn from a deck the wearer has since lost (IAP-4, IAP-8,
/// FR-JRN-10, docs/adr/0035): their words stay, and their art goes unless
/// the card is one of the deck's preview cards.
@MainActor
struct JournalLockedDeckTests {
  // MARK: Internal

  @Test
  func `an entry from a deck lost to a refund keeps its words and shows no art, in its row or its detail`(
  ) async throws {
    let entitlements = FakeEntitlementProvider(owned: [Self.premium])
    let model = try await Self.model(entitlements)
    #expect(model.thumbnail(for: Self.hidden) != nil)
    #expect(model.thumbnail(for: Self.preview) != nil)
    await entitlements.setOwned([])
    await model.load()
    #expect(model.entries.map(\.cardTitle).sorted() == ["The Emperor", "The Fool"])
    #expect(model.thumbnail(for: Self.hidden) == nil)
    #expect(model.thumbnail(for: Self.preview)?.url.lastPathComponent == "major.04.heic")

    model.open(Self.hidden)
    await model.findArt(forDetail: Self.hidden.id)
    let detail = try #require(model.detail(for: Self.hidden.id, locale: Self.posix))
    #expect(detail.entry == Self.hidden)
    let art = detail.cardDetailArt(unavailableLabel: "gone")
    #expect(art.imageURL == nil)
    #expect(art.unavailableLabel == "gone", "VoiceOver says the art is unavailable")
    #expect(art.tint.count == 3, "the placeholder is in the deck's colours")
    #expect(art.isReversed)
  }

  @Test
  func `a preview card's entry keeps its art after the refund`() async throws {
    let model = try await Self.model(FakeEntitlementProvider())
    model.open(Self.preview)
    await model.findArt(forDetail: Self.preview.id)
    let detail = try #require(model.detail(for: Self.preview.id, locale: Self.posix))
    let url = try #require(detail.cardDetailArt(unavailableLabel: "gone").imageURL)
    #expect(url.pathComponents.suffix(3) == [Self.premium, "cards", "major.04.heic"])
  }

  // MARK: Private

  private static let premium = "premium-test"
  private static let posix = Locale(identifier: "en_US_POSIX")

  /// The Fool, which the premium test deck does not preview.
  private static let hidden = JournalEntry.fixture(
    id: SequentialIDs.id(1),
    position: CardPosition.allCases[0],
    orientation: .reversed,
    cardTitle: "The Fool",
    deckID: premium,
  )

  /// The Emperor, which it does.
  private static let preview = JournalEntry.fixture(
    id: SequentialIDs.id(2),
    position: CardPosition.allCases[4],
    cardTitle: "The Emperor",
    deckID: premium,
  )

  /// A journal of one entry of each, loaded.
  private static func model(_ entitlements: FakeEntitlementProvider) async throws -> JournalModel {
    let library = DeckLibrary(
      source: BundleDeckSource(roots: [Repository.developmentDecks]),
      choices: InMemorySettingsStore(),
      entitlements: entitlements,
    )
    let model = try await JournalModel(
      store: JournalModels.store(holding: [hidden, preview]),
      decks: library,
      calendar: JournalModels.london(),
    )
    await model.load()
    return model
  }
}
