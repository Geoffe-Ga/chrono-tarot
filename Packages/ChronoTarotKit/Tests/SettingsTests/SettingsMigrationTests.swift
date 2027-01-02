import CryptoKit
import Foundation
import Testing
@testable import Settings

/// The one-time copy of the settings into the App Group's defaults (DATA-5,
/// docs/adr/0024). Each test uses two suites of its own, the old and the
/// new, named for the test and for this checkout, and removes them
/// afterwards, as `DefaultsSettingsStoreTests` does (#129, #142).
struct SettingsMigrationTests {
  // MARK: Internal

  /// Every switch and every list is carried over, the lists too (#168), so
  /// an upgrade keeps reversals, quick reveal, the retired hint and the
  /// recently viewed cards.
  @Test
  func `every setting and every list the old defaults hold is copied into the new ones`() async throws {
    try await Self.withSuites("CopiesAll") { old, oldName, new, newName in
      old.set(true, forKey: "reversals")
      old.set(true, forKey: "quickReveal")
      old.set(false, forKey: "scrollHintRetired")
      old.set(["major.13", "cups.2"], forKey: "recentCards")
      old.set("premium-test", forKey: "activeDeck")
      let copied = SettingsMigration.copyOnce(from: old, domain: oldName, to: new, domain: newName)
      #expect(copied == ["reversals", "quickReveal", "scrollHintRetired", "recentCards", "activeDeck"])
      let store = try #require(DefaultsSettingsStore(suiteName: newName))
      #expect(await store.isOn(.reversals))
      #expect(await store.isOn(.quickReveal))
      #expect(await !store.isOn(.scrollHintRetired))
      #expect(await store.list(.recentCards) == ["major.13", "cups.2"])
      #expect(await store.value(of: .activeDeck) == "premium-test")
    }
  }

  @Test
  func `the keys copied are every setting's, every list's and every choice's`() {
    #expect(SettingsMigration.keys == [
      "reversals", "quickReveal", "scrollHintRetired", "recentCards", "toldLostDecks", "activeDeck",
    ])
    #expect(!SettingsMigration.keys.contains(SettingsMigration.doneKey))
  }

  @Test
  func `the copy is made once: a later run copies nothing, even what changed in the old defaults`() async throws {
    try await Self.withSuites("Once") { old, oldName, new, newName in
      old.set(true, forKey: "reversals")
      SettingsMigration.copyOnce(from: old, domain: oldName, to: new, domain: newName)
      #expect(new.bool(forKey: SettingsMigration.doneKey))
      new.set(false, forKey: "reversals")
      old.set(true, forKey: "quickReveal")
      let again = SettingsMigration.copyOnce(from: old, domain: oldName, to: new, domain: newName)
      #expect(again.isEmpty)
      #expect(new.object(forKey: "reversals") as? Bool == false, "the wearer's later change stands")
      #expect(new.object(forKey: "quickReveal") == nil)
    }
  }

  @Test
  func `a value the new defaults already hold is never overwritten`() async throws {
    try await Self.withSuites("NoOverwrite") { old, oldName, new, newName in
      old.set(true, forKey: "reversals")
      old.set(["major.1"], forKey: "recentCards")
      new.set(false, forKey: "reversals")
      let copied = SettingsMigration.copyOnce(from: old, domain: oldName, to: new, domain: newName)
      #expect(copied == ["recentCards"])
      #expect(new.object(forKey: "reversals") as? Bool == false)
    }
  }

  @Test
  func `the old defaults are left as they were`() async throws {
    try await Self.withSuites("KeepsOld") { old, oldName, new, newName in
      old.set(true, forKey: "reversals")
      old.set(["major.1"], forKey: "recentCards")
      let before = try #require(old.persistentDomain(forName: oldName) as? [String: AnyHashable])
      SettingsMigration.copyOnce(from: old, domain: oldName, to: new, domain: newName)
      #expect(old.persistentDomain(forName: oldName) as? [String: AnyHashable] == before)
    }
  }

  @Test
  func `nothing stored copies nothing, and the copy is still marked done`() async throws {
    try await Self.withSuites("Empty") { old, oldName, new, newName in
      let copied = SettingsMigration.copyOnce(from: old, domain: oldName, to: new, domain: newName)
      #expect(copied.isEmpty)
      #expect(new.persistentDomain(forName: newName) as? [String: Bool] == [SettingsMigration.doneKey: true])
    }
  }

  @Test
  func `a key that is not a setting is left behind`() async throws {
    try await Self.withSuites("OnlySettings") { old, oldName, new, newName in
      old.set("something else", forKey: "unrelated")
      SettingsMigration.copyOnce(from: old, domain: oldName, to: new, domain: newName)
      #expect(new.object(forKey: "unrelated") == nil)
    }
  }

  /// A UI test pins each setting with a launch argument (QE-8). The copy
  /// reads what is stored, not the argument domain, so a pin is never
  /// written down. Modelled here by a value from another suite in the old
  /// defaults' search list, which `object(forKey:)` sees and the old
  /// domain does not hold. The argument and registration domains cannot
  /// model it: they are the whole test process's, and other tests read
  /// these keys at the same time.
  @Test
  func `a value the old defaults do not store, only answer, is not copied`() async throws {
    try await Self.withSuites("StoredOnly") { old, oldName, new, newName in
      try await Self.withSuites("StoredOnly.searched") { searched, searchedName, _, _ in
        searched.set(true, forKey: "reversals")
        old.addSuite(named: searchedName)
        #expect(old.bool(forKey: "reversals"), "the old defaults answer for the key")
        let copied = SettingsMigration.copyOnce(from: old, domain: oldName, to: new, domain: newName)
        #expect(copied.isEmpty)
        #expect(new.object(forKey: "reversals") == nil)
      }
    }
  }

  /// The marker is read as the new defaults answer it, not only from their
  /// own stored domain, so a marker they answer from anywhere stops the
  /// copy. Modelled, as above, by another suite in their search list.
  @Test
  func `a marker the new defaults answer for stops the copy`() async throws {
    try await Self.withSuites("MarkerAnswered") { old, oldName, new, newName in
      try await Self.withSuites("MarkerAnswered.searched") { searched, searchedName, _, _ in
        searched.set(true, forKey: SettingsMigration.doneKey)
        new.addSuite(named: searchedName)
        old.set(true, forKey: "reversals")
        let copied = SettingsMigration.copyOnce(from: old, domain: oldName, to: new, domain: newName)
        #expect(copied.isEmpty)
        #expect(new.persistentDomain(forName: newName) == nil)
      }
    }
  }

  // MARK: Private

  /// This checkout's own part of every suite name, as in
  /// `DefaultsSettingsStoreTests`.
  private static let checkout = SHA256.hash(data: Data(#filePath.utf8))
    .prefix(4)
    .map { String(format: "%02x", $0) }
    .joined()

  /// Runs `body` over two fresh suites named for `test`, the old and the new,
  /// with their names, and removes both afterwards.
  private static func withSuites(
    _ test: String,
    _ body: (UserDefaults, String, UserDefaults, String) async throws -> Void,
  ) async throws {
    let oldName = "ChronoTarotKit.SettingsMigrationTests.\(checkout).\(test).old"
    let newName = "ChronoTarotKit.SettingsMigrationTests.\(checkout).\(test).new"
    let old = try #require(UserDefaults(suiteName: oldName))
    let new = try #require(UserDefaults(suiteName: newName))
    old.removePersistentDomain(forName: oldName)
    new.removePersistentDomain(forName: newName)
    defer {
      old.removePersistentDomain(forName: oldName)
      new.removePersistentDomain(forName: newName)
    }
    try await body(old, oldName, new, newName)
  }
}
