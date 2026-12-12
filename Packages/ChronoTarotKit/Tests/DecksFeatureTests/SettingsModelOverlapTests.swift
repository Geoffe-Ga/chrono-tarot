import Settings
import Testing
@testable import DecksFeature

/// The Settings screen's model when its loads overlap, or a toggle changes
/// while its save is still writing (#142). `HeldSettingsStore` holds each
/// read or write until the test lets it return, so every interleaving here
/// is exact, with no sleeps.
@MainActor
struct SettingsModelOverlapTests {
  /// One model serves the whole app and loads each time the screen appears,
  /// so a quick dismiss and reopen overlaps two loads (#142). The first to
  /// finish must not enable the toggles while the second is still reading:
  /// a tap then would be overwritten by the second load's read, and the
  /// next save would write back the value just read.
  @Test
  func `a load that a newer load overtook leaves the toggles disabled, so no tap is lost`() async {
    let store = HeldSettingsStore(on: [])
    store.holdsReads = true
    let model = SettingsModel(store: store)
    let first = Task { await model.load() } // the screen appears
    await store.untilHolding(1)
    let second = Task { await model.load() } // it is dismissed and appears again
    await store.untilHolding(2)
    store.holdsReads = false
    store.releaseOldest() // the first load's read returns
    await first.value
    #expect(!SettingsScreen(model: model).isEnabled, "the first load enabled the toggles mid-way through the second")
    model.change(.reversals, to: true) // the wearer taps, if the toggle lets them
    let shown = model.reversals
    store.releaseOldest() // the second load's read returns
    await second.value
    await model.save()
    #expect(model.reversals == shown, "the second load overwrote the toggle the wearer had just flipped")
    #expect(store.stored.contains(.reversals) == shown, "the store does not hold what the toggle showed")
    #expect(SettingsScreen(model: model).isEnabled)
  }

  @Test
  func `a load that a newer load overtook does not put back the older value it read`() async {
    let store = HeldSettingsStore(on: [])
    store.holdsReads = true
    let model = SettingsModel(store: store)
    let first = Task { await model.load() }
    await store.untilHolding(1) // the first load has read reversals as off
    store.holdsReads = false
    await store.set(.reversals, to: true) // another writer
    await model.load() // the screen appears again, and reads it on
    #expect(model.reversals)
    store.releaseOldest() // the first load's stale read returns
    await first.value
    #expect(model.reversals, "the overtaken load put back the stale value it had read")
    #expect(SettingsScreen(model: model).isEnabled)
  }

  @Test
  func `a toggle flipped back while its save is writing is saved again`() async {
    let store = HeldSettingsStore(on: [])
    let model = SettingsModel(store: store)
    await model.load()
    store.holdsWrites = true
    model.change(.reversals, to: true)
    let saving = Task { await model.save() }
    await store.untilHolding(1) // the write of "on" has reached the store
    model.change(.reversals, to: false) // the wearer flips it back
    store.holdsWrites = false
    store.releaseOldest()
    await saving.value
    await model.save()
    #expect(!model.reversals)
    #expect(!store.stored.contains(.reversals), "the flip back made during the write was never saved")
  }

  /// SwiftUI cancels the view's save task when the toggles change again. A
  /// store that honours cancellation then drops the write, so the change must
  /// stay pending until a write of it has returned uncancelled (#142).
  @Test
  func `a save cancelled before its write lands keeps the change, and the next save writes it`() async {
    let store = HeldSettingsStore(on: [])
    let model = SettingsModel(store: store)
    await model.load()
    store.holdsWrites = true
    model.change(.reversals, to: true)
    let saving = Task { await model.save() }
    await store.untilHolding(1)
    saving.cancel()
    store.holdsWrites = false
    store.releaseOldest()
    await saving.value
    #expect(!store.stored.contains(.reversals), "the store drops a write into a cancelled task")
    await model.save()
    #expect(store.stored.contains(.reversals), "the cancelled save forgot the change, so it was never written")
  }
}
