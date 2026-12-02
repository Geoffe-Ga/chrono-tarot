import Testing
@testable import ReferenceFeature

struct ReferenceFeatureModuleTests {
  @Test
  func `the ReferenceFeature module builds and links into its tests`() {
    #expect(ReferenceFeatureModule.name == "ReferenceFeature")
  }
}
