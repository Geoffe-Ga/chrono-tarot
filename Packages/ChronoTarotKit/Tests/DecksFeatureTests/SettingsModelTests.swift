import Settings
import Testing
@testable import DecksFeature

/// The Settings screen's model (FR-SET-1): it shows what the store holds,
/// and writes each change back, so the next draw reads it.
@MainActor
struct SettingsModelTests {
  @Test
  func `before it loads, both toggles are off and disabled`() {
    let model = SettingsModel(store: InMemorySettingsStore(on: [.reversals, .quickReveal]))
    #expect(SettingsScreen(model: model) == SettingsScreen(reversals: false, quickReveal: false, isEnabled: false))
  }

  @Test
  func `on a first launch both toggles load off`() async {
    let model = SettingsModel(store: InMemorySettingsStore())
    await model.load()
    #expect(SettingsScreen(model: model) == SettingsScreen(reversals: false, quickReveal: false, isEnabled: true))
  }

  @Test
  func `it loads what the store holds`() async {
    let model = SettingsModel(store: InMemorySettingsStore(on: [.reversals]))
    await model.load()
    #expect(SettingsScreen(model: model) == SettingsScreen(reversals: true, quickReveal: false, isEnabled: true))
    let quick = SettingsModel(store: InMemorySettingsStore(on: [.quickReveal]))
    await quick.load()
    #expect(SettingsScreen(model: quick) == SettingsScreen(reversals: false, quickReveal: true, isEnabled: true))
  }

  @Test
  func `a toggle changed after loading is written to the store`() async {
    let store = InMemorySettingsStore()
    let model = SettingsModel(store: store)
    await model.load()
    model.reversals = true
    await model.save()
    #expect(await store.isOn(.reversals))
    #expect(await !store.isOn(.quickReveal))
    model.quickReveal = true
    model.reversals = false
    await model.save()
    #expect(await store.isOn(.quickReveal))
    #expect(await !store.isOn(.reversals))
  }

  @Test
  func `saving before the store has loaded writes nothing, so it cannot turn a setting off`() async {
    let store = InMemorySettingsStore(on: [.reversals, .quickReveal])
    let model = SettingsModel(store: store)
    await model.save()
    #expect(await store.isOn(.reversals))
    #expect(await store.isOn(.quickReveal))
  }

  @Test
  func `saving leaves the settings the screen does not show alone`() async {
    let store = InMemorySettingsStore(on: [.swipeHintRetired])
    let model = SettingsModel(store: store)
    await model.load()
    model.reversals = true
    await model.save()
    #expect(await store.isOn(.swipeHintRetired))
  }
}
