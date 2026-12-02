import Testing
@testable import DeckLibrary

struct DeckLibraryModuleTests {
  @Test
  func `the DeckLibrary module builds and links into its tests`() {
    #expect(DeckLibraryModule.name == "DeckLibrary")
  }
}
