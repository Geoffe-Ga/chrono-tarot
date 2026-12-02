import Testing
@testable import DrawFeature

struct DrawFeatureModuleTests {
  @Test
  func `the DrawFeature module builds and links into its tests`() {
    #expect(DrawFeatureModule.name == "DrawFeature")
  }
}
