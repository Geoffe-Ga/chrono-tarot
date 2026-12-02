import Testing
@testable import DrawService

struct DrawServiceModuleTests {
  @Test
  func `the DrawService module builds and links into its tests`() {
    #expect(DrawServiceModule.name == "DrawService")
  }
}
