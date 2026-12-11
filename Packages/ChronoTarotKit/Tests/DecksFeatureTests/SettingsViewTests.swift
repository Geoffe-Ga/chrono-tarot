import Settings
import Testing
@testable import DecksFeature

/// The Settings screen lays out before and after it loads, so no layout path
/// is left unbuilt (QE-9).
@MainActor
struct SettingsViewTests {
  @Test
  func `the settings view lays out before and after loading`() async {
    let model = SettingsModel(store: InMemorySettingsStore(on: [.reversals]))
    _ = SettingsView(model: model).body
    await model.load()
    _ = SettingsView(model: model).body
    #expect(model.reversals)
  }
}
