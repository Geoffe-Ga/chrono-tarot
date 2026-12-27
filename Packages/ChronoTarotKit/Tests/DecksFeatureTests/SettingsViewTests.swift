import Settings
import SwiftUI
import Testing
@testable import DecksFeature

/// The Settings screen lays out before and after it loads, so no layout path
/// is left unbuilt (QE-9), and its toggles go through the model (#125).
@MainActor
struct SettingsViewTests {
  @Test
  func `the settings view lays out before and after loading`() async {
    let model = SettingsModel(store: InMemorySettingsStore(on: [.reversals]))
    _ = SettingsView(model: model, decks: DecksModel(library: ScriptedDeckChoosing())).body
    await model.load()
    _ = SettingsView(model: model, decks: DecksModel(library: ScriptedDeckChoosing())).body
    #expect(model.reversals)
  }

  @Test
  func `each toggle shows its setting, and a flip is a change the model saves`() async {
    let store = InMemorySettingsStore(on: [.quickReveal])
    let model = SettingsModel(store: store)
    let view = SettingsView(model: model, decks: DecksModel(library: ScriptedDeckChoosing()))
    await model.load()
    #expect(!view.toggle(.reversals).wrappedValue)
    #expect(view.toggle(.quickReveal).wrappedValue)
    view.toggle(.reversals).wrappedValue = true
    view.toggle(.quickReveal).wrappedValue = false
    #expect(view.toggle(.reversals).wrappedValue)
    #expect(!view.toggle(.quickReveal).wrappedValue)
    await model.save()
    #expect(await store.isOn(.reversals))
    #expect(await !store.isOn(.quickReveal))
  }
}
