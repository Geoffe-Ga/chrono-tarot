import Foundation
import Testing
@testable import Settings

/// The live store, over `UserDefaults` (DATA-5). There is no in-memory
/// `UserDefaults`, so each test uses a suite named for the test and for this
/// run, and removes it afterwards, and none touches the standard defaults,
/// which belong to the host running the tests (#129, #142). Every other test
/// uses `InMemorySettingsStore`.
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

  /// Live/ hands the app's store the defaults to use (#126). Here they are a
  /// suite of the test's own, passed in as a second instance over the same
  /// suite, so the store's instance is never shared across isolation.
  @Test
  func `the store reads and writes exactly the defaults it is given`() async throws {
    let name = Self.suiteName("Injected")
    let defaults = try #require(UserDefaults(suiteName: name))
    defaults.removePersistentDomain(forName: name)
    defer { defaults.removePersistentDomain(forName: name) }
    let key = Setting.swipeHintRetired.rawValue
    defaults.set(true, forKey: key)
    let store = try DefaultsSettingsStore(defaults: #require(UserDefaults(suiteName: name)))
    #expect(await store.isOn(.swipeHintRetired), "the store should read what the given defaults hold")
    #expect(await !store.isOn(.reversals))
    await store.set(.swipeHintRetired, to: false)
    await store.set(.reversals, to: true)
    #expect(defaults.object(forKey: key) as? Bool == false, "the store should write to the given defaults")
    #expect(defaults.bool(forKey: Setting.reversals.rawValue))
  }

  @Test
  func `each setting has its own key`() {
    #expect(Set(Setting.allCases.map(\.rawValue)).count == Setting.allCases.count)
  }

  // MARK: Private

  /// This test run's own part of every suite name. Two `swift test`
  /// processes on one Mac, such as parallel lanes, would otherwise share a
  /// suite, and each would delete the other's with `removePersistentDomain`
  /// (#142).
  private static let run = UUID().uuidString

  /// A suite name that no app, no other test and no other test run uses.
  private static func suiteName(_ test: String) -> String {
    "ChronoTarotKit.SettingsTests.\(run).\(test)"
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
