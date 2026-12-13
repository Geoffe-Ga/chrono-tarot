import Foundation
import Journal
import TarotCore
import Testing
import TestSupport
@testable import JournalFeature

/// Entry detail shows a saved draw from its snapshot (FR-JRN-3,
/// FR-JRN-10): the card's name, orientation, date and time, deck, meaning
/// as it was when drawn, and note, with the card's art, or a placeholder in
/// the deck's colours when the art is gone. Opening it is a value on the
/// model's path (ARCH-11).
@MainActor
struct JournalEntryDetailTests {
  // MARK: Internal

  @Test
  func `opening an entry pushes its detail onto the path, once`() async throws {
    let model = try await Self.model(holding: [Self.fool, Self.tower])
    model.open(Self.tower)
    #expect(model.path == [.entry(Self.tower.id)])
    model.open(Self.tower)
    #expect(model.path == [.entry(Self.tower.id)], "a second tap on the same entry pushes nothing more")
    model.path = []
    #expect(model.path.isEmpty, "the system's Back clears the path")
  }

  @Test
  func `detail shows the entry's own words, never the deck's words now`() async throws {
    // The fixture deck's own title for the first card is not this one, and
    // its meaning is not this snapshot's: the detail shows the snapshot.
    let renamed = JournalEntry.fixture(
      id: SequentialIDs.id(7),
      cardTitle: "Le Mat",
      deckName: "A Renamed Deck",
      note: "  A quiet morning.\n",
    )
    let model = try await Self.model(holding: [renamed])
    model.open(renamed)
    let detail = try #require(model.detail(for: renamed.id, locale: Self.posix))
    #expect(detail.entry == renamed)
    #expect(detail.entry.cardTitle == "Le Mat")
    #expect(detail.entry.deckName == "A Renamed Deck")
    #expect(detail.entry.meaning == "The meaning of Le Mat.")
    #expect(detail.note == "A quiet morning.")
  }

  @Test(arguments: [nil, "", " \n "])
  func `an entry with no note, or only blank space, shows no note`(note: String?) async throws {
    let entry = JournalEntry.fixture(note: note)
    let model = try await Self.model(holding: [entry])
    let detail = try #require(model.detail(for: entry.id, locale: Self.posix))
    #expect(detail.note == nil)
  }

  @Test
  func `an entry that is not loaded has no detail`() async throws {
    let model = try await Self.model(holding: [Self.fool])
    #expect(model.detail(for: Self.tower.id, locale: Self.posix) == nil)
  }

  /// NFR-7, 8.6: the date and time of the draw, in the zone it was drawn
  /// in, in the locale's abbreviated date and short time, whatever zone the
  /// watch is in now. An unknown zone is read in the calendar's.
  @Test
  func `detail's date is the draw's date and time in its own zone, formatted for the locale`() async throws {
    let instant = Date(timeIntervalSince1970: 1_797_089_400)
    let tokyo = JournalEntry.fixture(id: SequentialIDs.id(1), drawnAt: instant, timeZoneID: "Asia/Tokyo")
    let london = JournalEntry.fixture(id: SequentialIDs.id(2), drawnAt: instant, timeZoneID: "Europe/London")
    let unknown = JournalEntry.fixture(id: SequentialIDs.id(3), drawnAt: instant, timeZoneID: "Mars/Olympus_Mons")
    let model = try await Self.model(holding: [tokyo, london, unknown])
    let english = Locale(identifier: "en_US")

    let tokyoDate = try #require(model.detail(for: tokyo.id, locale: english)).date
    let londonDate = try #require(model.detail(for: london.id, locale: english)).date
    let unknownDate = try #require(model.detail(for: unknown.id, locale: english)).date
    // How the locale joins the date to the time differs between releases
    // of the system's formats, so each part is checked on its own.
    #expect(Self.plain(tokyoDate).hasPrefix("Dec 13, 2026"))
    #expect(Self.plain(tokyoDate).hasSuffix("12:30 AM"))
    #expect(Self.plain(londonDate).hasPrefix("Dec 12, 2026"))
    #expect(Self.plain(londonDate).hasSuffix("3:30 PM"))
    #expect(unknownDate == londonDate, "an unknown zone is read in the calendar's, London's")

    // In a calendar far from GMT, so the calendar's zone, not GMT, is the
    // fallback: Tokyo's date and time.
    var tokyoCalendar = Calendar(identifier: .gregorian)
    tokyoCalendar.timeZone = try #require(TimeZone(identifier: "Asia/Tokyo"))
    let inTokyo = try await JournalModel(
      store: JournalModels.store(holding: [unknown]),
      decks: JournalModels.library(),
      calendar: tokyoCalendar,
    )
    await inTokyo.load(findingArt: false)
    let unknownInTokyo = try #require(inTokyo.detail(for: unknown.id, locale: english)).date
    #expect(unknownInTokyo == tokyoDate, "an unknown zone is read in the calendar's, Tokyo's")
  }

  @Test
  func `a reversed entry's detail lies reversed and says so, and an upright one does not`() async throws {
    let reversed = JournalEntry.fixture(id: SequentialIDs.id(1), orientation: .reversed)
    let upright = JournalEntry.fixture(id: SequentialIDs.id(2), orientation: .upright)
    let model = try await Self.model(holding: [reversed, upright])
    let reversedDetail = try #require(model.detail(for: reversed.id, locale: Self.posix))
    let uprightDetail = try #require(model.detail(for: upright.id, locale: Self.posix))
    #expect(reversedDetail.isReversed)
    #expect(reversedDetail.orientationCopy == .reversed)
    #expect(!uprightDetail.isReversed)
    #expect(uprightDetail.orientationCopy == .upright)
  }

  /// A11Y-1, owner ruling 3 on #29: VoiceOver reads detail's heading as the
  /// card's name, its orientation and the deck's name, in that order,
  /// through the row's own line. The format is given explicitly, as
  /// JournalRowTests explains.
  @Test
  func `detail reads to VoiceOver as its name, orientation and deck, as the row does`() async throws {
    let reversed = JournalEntry.fixture(orientation: .reversed, deckName: "Development Deck")
    let model = try await Self.model(holding: [reversed])
    let detail = try #require(model.detail(for: reversed.id, locale: Self.posix))
    #expect(
      detail.accessibilityLabel(format: "%1$@, %2$@, %3$@")
        == "The Fool, \(JournalCopy.reversed.string), Development Deck",
    )
    #expect(detail.accessibilityLabel == detail.accessibilityLabel(format: JournalCopy.entryLabel.string))
    let row = JournalRow(entry: reversed, thumbnail: nil, time: "")
    #expect(detail.accessibilityLabel == row.accessibilityLabel)
  }

  /// A reload, which follows every save and change of page, keeps an open
  /// detail while its entry is still in the journal, and pops it if not.
  @Test
  func `a reload keeps an open detail whose entry remains and pops one whose entry is gone`() async throws {
    let store = GatedReadJournalStore()
    await store.append(Self.fool)
    await store.append(Self.tower)
    let model = try JournalModels.model(store)
    await model.load()
    model.open(Self.tower)
    await model.findArt(forDetail: Self.tower.id)

    await model.load()
    #expect(model.path == [.entry(Self.tower.id)])
    let kept = try #require(model.detail(for: Self.tower.id, locale: Self.posix))
    #expect(kept.art != .finding, "a reload keeps the art found")

    await store.remove(Self.tower.id)
    await model.load()
    #expect(model.path.isEmpty, "the entry is gone from the journal, so its detail is popped")
  }

  /// AC 10: a reload reads as many entries as are loaded, so after a save
  /// the oldest loaded entry falls outside its window. It is not gone, so
  /// its open detail stays, and still reads as it did.
  @Test
  func `a reload keeps an open detail whose entry is past the reload's window`() async throws {
    let entries = JournalModels.entries(60)
    let store = await JournalModels.gated(holding: entries)
    let model = try JournalModels.model(store)
    await model.load()
    await model.loadMore()
    let oldest = try #require(model.entries.last)
    #expect(model.entries.count == 60)
    model.open(oldest)

    await store.append(JournalEntry.fixture(
      id: SequentialIDs.id(500),
      drawnAt: Date(timeIntervalSince1970: 1_900_000_000),
    ))
    await model.load()

    #expect(!model.entries.contains(oldest), "the reload's window stops short of the oldest entry")
    #expect(model.path == [.entry(oldest.id)], "its entry is still in the journal, so its detail stays")
    #expect(try #require(model.detail(for: oldest.id, locale: Self.posix)).entry == oldest)
  }

  /// Closing a detail forgets the entry it opened, so an entry later gone
  /// from the journal has no detail to show.
  @Test
  func `a closed detail forgets its entry`() async throws {
    let store = GatedReadJournalStore()
    await store.append(Self.fool)
    await store.append(Self.tower)
    let model = try JournalModels.model(store)
    await model.load()
    model.open(Self.tower)
    model.path = []
    await store.remove(Self.tower.id)
    await model.load()
    #expect(model.detail(for: Self.tower.id, locale: Self.posix) == nil)
  }

  /// A store that cannot say whether an entry is gone pops nothing.
  @Test
  func `a reload that cannot confirm an entry is gone keeps its detail`() async throws {
    let store = GatedReadJournalStore()
    await store.append(Self.fool)
    await store.append(Self.tower)
    let model = try JournalModels.model(store)
    await model.load()
    model.open(Self.tower)
    await store.remove(Self.tower.id)
    await store.failNextEntries()
    await model.load()
    #expect(model.path == [.entry(Self.tower.id)])
  }

  @Test
  func `a reload that fails keeps an open detail`() async throws {
    let store = GatedReadJournalStore()
    await store.append(Self.tower)
    let model = try JournalModels.model(store)
    await model.load()
    model.open(Self.tower)
    await store.failNextRead()
    await model.load()
    #expect(model.loadFailed)
    #expect(model.path == [.entry(Self.tower.id)])
  }

  /// Opening detail reads no page of the journal: only the art is looked up.
  @Test
  func `opening detail does not reload the journal`() async throws {
    let store = GatedReadJournalStore()
    await store.append(Self.tower)
    let model = try JournalModels.model(store)
    await model.load()
    let reads = await store.pageReads
    model.open(Self.tower)
    await model.findArt(forDetail: Self.tower.id)
    #expect(await store.pageReads == reads)
  }

  // MARK: Private

  /// A locale whose formats do not change between releases.
  private static let posix = Locale(identifier: "en_US_POSIX")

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

  /// A loaded model over a journal holding `entries`.
  private static func model(holding entries: [JournalEntry]) async throws -> JournalModel {
    let model = try await JournalModels.model(JournalModels.store(holding: entries))
    await model.load()
    return model
  }

  /// `text` with the narrow no-break space the locale's style puts before
  /// AM and PM made a plain space.
  private static func plain(_ text: String) -> String {
    text.replacing("\u{202F}", with: " ")
  }
}
