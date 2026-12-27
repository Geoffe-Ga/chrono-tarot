import Settings
import Testing
@testable import DecksFeature

/// The Settings screen's model when its loads overlap, or a toggle changes
/// while its save is still writing (#142). `HeldSettingsStore` holds each
/// read or write until the test lets it return, so every interleaving here
/// is exact, with no sleeps.
///
/// Each caller runs in a task group of its own, so `cancelAll()` on that
/// group cancels that caller and no other, and the end of a group's scope
/// waits for it (structured concurrency only, ARCH-8). The groups nest, and
/// the innermost body drives the order of events. A held call that is never
/// released would hang, so the suite has a time limit and fails instead.
@MainActor
@Suite(.timeLimit(.minutes(1)))
struct SettingsModelOverlapTests {
  /// One model serves the whole app and loads each time the screen appears,
  /// so a quick dismiss and reopen overlaps two loads (#142). The first to
  /// finish must not enable the toggles while the second is still reading:
  /// a tap then would be overwritten by the second load's read, and the
  /// next save would write back the value just read.
  @Test
  func `a load that a newer load overtook leaves the toggles disabled, so no tap is lost`() async throws {
    let store = HeldSettingsStore(on: [])
    store.holdsReads = true
    let model = SettingsModel(store: store)
    let shown = try await withThrowingTaskGroup(of: Void.self) { second in
      try await withThrowingTaskGroup(of: Void.self) { first in
        first.addTask { await model.load() } // the screen appears
        try await store.untilHolding(1)
        second.addTask { await model.load() } // it is dismissed and appears again
        try await store.untilHolding(2)
        store.holdsReads = false
        store.releaseOldest() // the first load's read returns
        try await first.next()
      }
      #expect(!SettingsScreen(model: model).isEnabled, "the first load enabled the toggles mid-way through the second")
      model.change(.reversals, to: true) // the wearer taps, if the toggle lets them
      let shown = model.reversals
      store.releaseOldest() // the second load's read returns
      try await second.next()
      return shown
    }
    await model.save()
    #expect(model.reversals == shown, "the second load overwrote the toggle the wearer had just flipped")
    #expect(store.stored.contains(.reversals) == shown, "the store does not hold what the toggle showed")
    #expect(SettingsScreen(model: model).isEnabled)
  }

  @Test
  func `a load that a newer load overtook does not put back the older value it read`() async throws {
    let store = HeldSettingsStore(on: [])
    store.holdsReads = true
    let model = SettingsModel(store: store)
    try await withThrowingTaskGroup(of: Void.self) { first in
      first.addTask { await model.load() }
      try await store.untilHolding(1) // the first load has read reversals as off
      store.holdsReads = false
      await store.set(.reversals, to: true) // another writer
      await model.load() // the screen appears again, and reads it on
      #expect(model.reversals)
      store.releaseOldest() // the first load's stale read returns
      try await first.next()
    }
    #expect(model.reversals, "the overtaken load put back the stale value it had read")
    #expect(SettingsScreen(model: model).isEnabled)
  }

  @Test
  func `a toggle flipped back while its save is writing is saved again`() async throws {
    let store = HeldSettingsStore(on: [])
    let model = SettingsModel(store: store)
    await model.load()
    store.holdsWrites = true
    model.change(.reversals, to: true)
    try await withThrowingTaskGroup(of: Void.self) { saving in
      saving.addTask { await model.save() }
      try await store.untilHolding(1) // the write of "on" has reached the store
      model.change(.reversals, to: false) // the wearer flips it back
      store.holdsWrites = false
      store.releaseOldest()
      try await saving.next()
    }
    await model.save()
    #expect(!model.reversals)
    #expect(!store.stored.contains(.reversals), "the flip back made during the write was never saved")
  }

  /// SwiftUI cancels the view's save task when the toggles change again. A
  /// store that honours cancellation then drops the write, so the change must
  /// stay pending until a write of it has returned uncancelled (#142).
  @Test
  func `a save cancelled before its write lands keeps the change, and the next save writes it`() async throws {
    let store = HeldSettingsStore(on: [])
    let model = SettingsModel(store: store)
    await model.load()
    store.holdsWrites = true
    model.change(.reversals, to: true)
    try await withThrowingTaskGroup(of: Void.self) { saving in
      saving.addTask { await model.save() }
      try await store.untilHolding(1)
      saving.cancelAll()
      store.holdsWrites = false
      store.releaseOldest()
      try await saving.next()
    }
    #expect(!store.stored.contains(.reversals), "the store drops a write into a cancelled task")
    await model.save()
    #expect(store.stored.contains(.reversals), "the cancelled save forgot the change, so it was never written")
  }
}
