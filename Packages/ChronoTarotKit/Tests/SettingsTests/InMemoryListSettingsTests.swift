import Testing
@testable import Settings

/// The in-memory store's list settings, beside its Bool ones (docs/adr/0022).
struct InMemoryListSettingsTests {
  @Test(arguments: SettingList.allCases)
  func `an unset list reads as empty`(list: SettingList) async {
    let store: any ListSettingsStore = InMemorySettingsStore()
    #expect(await store.list(list).isEmpty)
  }

  @Test
  func `a list round-trips in order`() async {
    let store: any ListSettingsStore = InMemorySettingsStore()
    await store.set(.recentCards, to: ["major.13", "major.17"])
    #expect(await store.list(.recentCards) == ["major.13", "major.17"])
    await store.set(.recentCards, to: ["major.17"])
    #expect(await store.list(.recentCards) == ["major.17"])
  }

  @Test
  func `a store can start with a list already held`() async {
    let store = InMemorySettingsStore(lists: [.recentCards: ["cups.02"]])
    #expect(await store.list(.recentCards) == ["cups.02"])
  }

  @Test
  func `writing a list leaves every Bool setting as it was, and the other way round`() async {
    let store = InMemorySettingsStore(on: [.quickReveal])
    await store.set(.recentCards, to: ["major.13"])
    #expect(await store.isOn(.quickReveal))
    #expect(await !store.isOn(.reversals))
    await store.set(.reversals, to: true)
    #expect(await store.list(.recentCards) == ["major.13"])
  }
}
