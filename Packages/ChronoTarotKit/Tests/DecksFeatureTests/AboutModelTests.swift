import DeckLibrary
import Testing
import TestSupport
@testable import DecksFeature

/// About credits every deck in its manifest's words, and says so when it
/// cannot (FR-SET-1, REL-6).
@Suite(.timeLimit(.minutes(5)))
@MainActor
struct AboutModelTests {
  @Test
  func `it credits every deck in the app, one the wearer does not own included`() async throws {
    let library = DeckLibrary(source: BundleDeckSource(roots: [Repository.developmentDecks]))
    #expect(try await library.decks().map(\.isOwned) == [true, false])
    let model = AboutModel(version: "1.0", library: library)
    #expect(model.credits == .loading)
    await model.load()
    #expect(try await model.credits == .ready(library.attributions()))
    guard case let .ready(decks) = model.credits else {
      Issue.record("the credits should be read")
      return
    }

    #expect(decks.map(\.name) == ["Development Deck", "Premium Test Deck"])
  }

  @Test
  func `decks that cannot be read say so, until About is opened again`() async throws {
    let library = ScriptedDeckCrediting(failing: true)
    let model = AboutModel(version: "1.0", library: library)
    await model.load()
    #expect(model.credits == .failed)
    await library.setFailing(false)
    await model.load()
    #expect(try await model.credits == .ready(library.attributions()))
    // The packs do not change while the app runs, so what was read stands.
    let read = model.credits
    await library.setFailing(true)
    await model.load()
    #expect(model.credits == read)
  }

  @Test
  func `closing About while the decks are read is not a failure`() async throws {
    let library = ScriptedDeckCrediting(failing: true)
    await library.hold()
    let model = AboutModel(version: "1.0", library: library)
    let load = Call { await model.load() }
    try await waitUntil("the read is held") { await library.heldCount == 1 }
    load.cancel()
    try await load.value("the read ends")
    #expect(model.credits == .loading)
  }

  @Test
  func `the version is shown as the app was built with it, and left out when it is not known`() throws {
    let library = ScriptedDeckCrediting()
    let line = try #require(AboutModel(version: "10.2.1", library: library).versionLine)
    #expect(line == SettingsCopy.aboutVersion.string.replacing("%@", with: "10.2.1"))
    #expect(AboutModel(version: nil, library: library).versionLine == nil)
  }

  @Test
  func `a tap opens it, and Settings opens again on its list`() {
    let model = AboutModel(version: "1.0", library: ScriptedDeckCrediting())
    #expect(!model.isOpen)
    model.open()
    #expect(model.isOpen)
    model.openOnList()
    #expect(!model.isOpen)
  }
}
