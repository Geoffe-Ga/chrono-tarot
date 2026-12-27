import Testing
@testable import Settings

/// The in-memory store keeps choices as the live one does (DATA-5).
struct InMemoryChoiceSettingsTests {
  @Test
  func `a choice is unset, or what the store was made with, until another is made`() async {
    #expect(await InMemorySettingsStore().value(of: .activeDeck) == nil)
    let store = InMemorySettingsStore(choices: [.activeDeck: "premium-test"])
    #expect(await store.value(of: .activeDeck) == "premium-test")
    await store.set(.activeDeck, to: "fixture-deck")
    #expect(await store.value(of: .activeDeck) == "fixture-deck")
  }
}
