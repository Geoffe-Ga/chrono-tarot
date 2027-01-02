import CryptoKit
import Foundation
import Testing
@testable import Settings

/// The live store, over `UserDefaults` (DATA-5). There is no in-memory
/// `UserDefaults`, so each test uses a suite named for the test and for this
/// checkout, and removes it afterwards, and none touches the standard
/// defaults, which belong to the host running the tests (#129, #142). Every
/// other test uses `InMemorySettingsStore`.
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
      await store.set(.scrollHintRetired, to: true)
      let relaunched = try #require(DefaultsSettingsStore(suiteName: Self.suiteName("Relaunch")))
      #expect(await relaunched.isOn(.scrollHintRetired))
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
    let key = Setting.scrollHintRetired.rawValue
    defaults.set(true, forKey: key)
    let store = try DefaultsSettingsStore(defaults: #require(UserDefaults(suiteName: name)))
    #expect(await store.isOn(.scrollHintRetired), "the store should read what the given defaults hold")
    #expect(await !store.isOn(.reversals))
    await store.set(.scrollHintRetired, to: false)
    await store.set(.reversals, to: true)
    #expect(defaults.object(forKey: key) as? Bool == false, "the store should write to the given defaults")
    #expect(defaults.bool(forKey: Setting.reversals.rawValue))
  }

  @Test
  func `each setting has its own key`() {
    #expect(Set(Setting.allCases.map(\.rawValue)).count == Setting.allCases.count)
  }

  @Test
  func `no list setting or choice shares a key with another setting`() {
    let keys = Setting.allCases.map(\.rawValue) + SettingList.allCases.map(\.rawValue)
      + SettingChoice.allCases.map(\.rawValue)
    #expect(Set(keys).count == keys.count)
  }

  @Test(arguments: SettingList.allCases)
  func `nothing stored reads as an empty list`(list: SettingList) async throws {
    try await Self.withSuite("EmptyList.\(list.rawValue)") { store, _ in
      #expect(await store.list(list).isEmpty)
    }
  }

  @Test
  func `a list round-trips through the defaults under its own key, in order`() async throws {
    try await Self.withSuite("ListRoundTrip") { store, defaults in
      await store.set(.recentCards, to: ["major.13", "major.17"])
      #expect(await store.list(.recentCards) == ["major.13", "major.17"])
      #expect(defaults.stringArray(forKey: "recentCards") == ["major.13", "major.17"])
      let relaunched = try #require(DefaultsSettingsStore(suiteName: Self.suiteName("ListRoundTrip")))
      #expect(await relaunched.list(.recentCards) == ["major.13", "major.17"], "a relaunch reads the same list")
    }
  }

  @Test
  func `a stored value that is not a list of strings reads as an empty list`() async throws {
    try await Self.withSuite("ListGarbage") { store, defaults in
      defaults.set("major.13", forKey: "recentCards")
      #expect(await store.list(.recentCards).isEmpty)
      defaults.set([1, 2], forKey: "recentCards")
      #expect(await store.list(.recentCards).isEmpty)
    }
  }

  @Test
  func `a choice is unset until it is made, and a relaunch reads the one last made`() async throws {
    try await Self.withSuite("Choice") { store, defaults in
      #expect(await store.value(of: .activeDeck) == nil)
      await store.set(.activeDeck, to: "waite-smith-1909")
      await store.set(.activeDeck, to: "premium-test")
      #expect(defaults.string(forKey: "activeDeck") == "premium-test")
      let relaunched = try #require(DefaultsSettingsStore(suiteName: Self.suiteName("Choice")))
      #expect(await relaunched.value(of: .activeDeck) == "premium-test")
    }
  }

  /// The UI tests pin a choice unset with `-activeDeck ()`, which
  /// `UserDefaults` reads as an empty array (QE-8).
  @Test
  func `a stored value that is not a string, such as the UI tests' pin, reads as unset`() async throws {
    try await Self.withSuite("ChoicePin") { store, defaults in
      defaults.set([String](), forKey: "activeDeck")
      #expect(await store.value(of: .activeDeck) == nil)
    }
  }

  // MARK: Private

  /// This checkout's own part of every suite name: the first 8 hex digits
  /// of the SHA-256 of this file's path, as `scripts/watch-sim.sh` names a
  /// checkout's simulators. Parallel lanes run in different checkouts, so
  /// they never share a suite or delete each other's with
  /// `removePersistentDomain` (#142).
  ///
  /// It is fixed per checkout rather than new per run because a suite's
  /// file outlives it. `removePersistentDomain` leaves an empty plist, and
  /// the preferences daemon writes it again after the test deletes it, so a
  /// name new each run would leave a file per suite per run, without bound.
  /// A name per checkout leaves one file per suite per checkout, reused by
  /// every run. Run one test process per checkout at a time, as the gate
  /// does (docs/linting.md).
  private static let checkout = SHA256.hash(data: Data(#filePath.utf8))
    .prefix(4)
    .map { String(format: "%02x", $0) }
    .joined()

  /// A suite name that no app, no other test and no other checkout uses.
  private static func suiteName(_ test: String) -> String {
    "ChronoTarotKit.SettingsTests.\(checkout).\(test)"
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
