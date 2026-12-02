import Testing
@testable import TarotCore

struct TarotCoreModuleTests {
  @Test
  func `the TarotCore module builds and links into its tests`() {
    #expect(TarotCoreModule.name == "TarotCore")
  }
}
