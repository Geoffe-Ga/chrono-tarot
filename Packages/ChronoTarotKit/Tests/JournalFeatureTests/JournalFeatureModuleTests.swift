import Testing
@testable import JournalFeature

struct JournalFeatureModuleTests {
  @Test
  func `the JournalFeature module builds and links into its tests`() {
    #expect(JournalFeatureModule.name == "JournalFeature")
  }
}
