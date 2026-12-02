import Testing
@testable import AppShell

struct RootModelTests {
  @Test
  @MainActor
  func `the app opens on the Draw area`() {
    let model = RootModel()
    #expect(model.selectedArea == .draw)
  }
}
