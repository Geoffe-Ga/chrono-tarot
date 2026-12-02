import Testing
@testable import DeckStore

struct DeckStoreModuleTests {
  @Test
  func `the DeckStore module builds and links into its tests`() {
    #expect(DeckStoreModule.name == "DeckStore")
  }
}
