import Foundation
import Testing
@testable import Settings

/// The live store, over `UserDefaults` (DATA-5). There is no in-memory
/// `UserDefaults`, so each test uses its own uniquely named suite and removes
/// it afterwards; every other test uses `InMemorySettingsStore`.
struct DefaultsSettingsStoreTests {
  // MARK: Internal

  @Test
  func `nothing stored reads as off, so reversals and quick reveal start off`() async throws {
    try await Self.withSuite("Empty") { store, _ in
      for setting in Setting.allCases {
        #expect(await !store.isOn(setting), "\(setting) should be off when nothing is stored")
      }
    }
  }

  @Test(arguments: Setting.allCases)
  func `each setting round-trips through the defaults under its own key`(setting: Setting) async throws {
    try await Self.withSuite("RoundTrip.\(setting.rawValue)") { store, defaults in
      await store.set(setting, to: true)
      #expect(await store.isOn(setting))
      #expect(defaults.bool(forKey: setting.rawValue))
      await store.set(setting, to: false)
      #expect(await !store.isOn(setting))
      #expect(defaults.object(forKey: setting.rawValue) as? Bool == false)
    }
  }

  @Test
  func `a second store over the same suite reads what the first one wrote, as a relaunch would`() async throws {
    try await Self.withSuite("Relaunch") { store, _ in
      await store.set(.swipeHintRetired, to: true)
      let relaunched = try #require(DefaultsSettingsStore(suiteName: Self.suiteName("Relaunch")))
      #expect(await relaunched.isOn(.swipeHintRetired))
    }
  }

  @Test
  func `a suite name the system reserves makes no store`() {
    #expect(DefaultsSettingsStore(suiteName: "NSGlobalDomain") == nil)
  }

  @Test
  func `the app's store reads and writes the standard defaults`() async {
    // The value the test host held is put back afterwards, so nothing of the
    // host's own defaults changes.
    let standard = UserDefaults.standard
    let key = Setting.swipeHintRetired.rawValue
    let before = standard.object(forKey: key)
    defer { standard.set(before, forKey: key) }
    let store = DefaultsSettingsStore()
    standard.set(true, forKey: key)
    #expect(await store.isOn(.swipeHintRetired), "the store should read what the standard defaults hold")
    await store.set(.swipeHintRetired, to: false)
    #expect(standard.object(forKey: key) as? Bool == false, "the store should write to the standard defaults")
  }

  @Test
  func `each setting has its own key`() {
    #expect(Set(Setting.allCases.map(\.rawValue)).count == Setting.allCases.count)
  }

  // MARK: Private

  /// A suite name that no app and no other test uses.
  private static func suiteName(_ test: String) -> String {
    "ChronoTarotKit.SettingsTests.\(test)"
  }

  /// Runs `body` over a store and the defaults of a fresh suite named for
  /// `test`, and removes the suite afterwards.
  private static func withSuite(
    _ test: String,
    _ body: (DefaultsSettingsStore, UserDefaults) async throws -> Void,
  ) async throws {
    let name = suiteName(test)
    let defaults = try #require(UserDefaults(suiteName: name))
    defaults.removePersistentDomain(forName: name)
    defer { defaults.removePersistentDomain(forName: name) }
    let store = try #require(DefaultsSettingsStore(suiteName: name))
    try await body(store, defaults)
  }
}
