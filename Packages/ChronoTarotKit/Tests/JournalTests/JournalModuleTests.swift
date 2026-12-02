import Testing
@testable import Journal

struct JournalModuleTests {
  @Test
  func `the Journal module builds and links into its tests`() {
    #expect(JournalModule.name == "Journal")
  }
}
