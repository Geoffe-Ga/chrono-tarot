import Testing
@testable import DesignSystem

struct DesignSystemModuleTests {
  @Test
  func `the DesignSystem module builds and links into its tests`() {
    #expect(DesignSystemModule.name == "DesignSystem")
  }
}
