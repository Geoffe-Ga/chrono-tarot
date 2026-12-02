import Testing
@testable import DecksFeature

struct DecksFeatureModuleTests {
  @Test
  func `the DecksFeature module builds and links into its tests`() {
    #expect(DecksFeatureModule.name == "DecksFeature")
  }
}
