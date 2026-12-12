import Testing
@testable import Settings

// MARK: - InMemorySettingsStoreTests

/// The in-memory store every test of the features uses (QE-7).
struct InMemorySettingsStoreTests {
  @Test(arguments: Setting.allCases)
  func `every setting is off until it is turned on`(setting: Setting) async {
    let store: any SettingsStore = InMemorySettingsStore()
    #expect(await !store.isOn(setting))
  }

  @Test(arguments: Setting.allCases)
  func `a setting turned on reads on, and turned off again reads off`(setting: Setting) async {
    let store: any SettingsStore = InMemorySettingsStore()
    await store.set(setting, to: true)
    #expect(await store.isOn(setting))
    await store.set(setting, to: false)
    #expect(await !store.isOn(setting))
  }

  @Test
  func `turning one setting on leaves the others off`() async {
    let store = InMemorySettingsStore()
    await store.set(.reversals, to: true)
    #expect(await store.isOn(.reversals))
    #expect(await !store.isOn(.quickReveal))
    #expect(await !store.isOn(.swipeHintRetired))
  }

  @Test
  func `a store can start with settings already on`() async {
    let store = InMemorySettingsStore(on: [.quickReveal])
    #expect(await store.isOn(.quickReveal))
    #expect(await !store.isOn(.reversals))
  }
}

// MARK: - InMemoryListSettingsTests
