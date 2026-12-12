import Settings
import Testing
@testable import DecksFeature

/// The Settings screen's model (FR-SET-1): it shows what the store holds,
/// and writes back only what the wearer changes, so the next draw reads it
/// and no other writer's value is overwritten (#125).
@MainActor
struct SettingsModelTests {
  // MARK: Internal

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
    model.change(.reversals, to: true)
    #expect(model.reversals)
    await model.save()
    #expect(await store.isOn(.reversals))
    #expect(await !store.isOn(.quickReveal))
    model.change(.quickReveal, to: true)
    model.change(.reversals, to: false)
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
  func `a change made before the store has loaded is ignored, as the toggles are disabled`() async {
    let store = ProbeSettingsStore(on: [.reversals])
    let model = SettingsModel(store: store)
    model.change(.reversals, to: false)
    #expect(!model.reversals)
    await model.load()
    await model.save()
    #expect(model.reversals, "the stored value shows once it loads")
    #expect(store.writes.isEmpty, "nothing changed after loading, so nothing is written")
  }

  @Test
  func `saving leaves the settings the screen does not show alone`() async {
    let store = ProbeSettingsStore(on: [.swipeHintRetired])
    let model = SettingsModel(store: store)
    await model.load()
    model.change(.reversals, to: true)
    model.change(.swipeHintRetired, to: false)
    #expect(!model.isOn(.swipeHintRetired), "the screen does not show the swipe hint")
    model.change(.swipeHintRetired, to: true)
    #expect(!model.isOn(.swipeHintRetired), "the screen does not show the swipe hint")
    await model.save()
    #expect(store.isOn(.swipeHintRetired))
    #expect(store.writes.map(\.setting) == [.reversals], "only the shown setting that changed is written")
  }

  @Test
  func `reopening Settings writes nothing back, so another writer's newer value survives`() async {
    let store = InMemorySettingsStore()
    let model = SettingsModel(store: store)
    await model.load() // the first time the sheet opens: reversals off
    await store.set(.reversals, to: true) // another writer while the sheet is closed (#43, an App Intent)
    await model.save() // what the view's id-keyed task runs as the sheet appears again
    await model.load()
    #expect(await store.isOn(.reversals), "the reopened screen wrote its cached value back")
    #expect(model.reversals, "the reopened screen should show the other writer's value")
  }

  @Test
  func `changing one toggle leaves another writer's newer value of the other alone`() async {
    let store = InMemorySettingsStore()
    let model = SettingsModel(store: store)
    await model.load()
    await store.set(.quickReveal, to: true) // the other writer
    model.change(.reversals, to: true)
    await model.save()
    #expect(await store.isOn(.reversals))
    #expect(await store.isOn(.quickReveal), "saving reversals rewrote quick reveal with the screen's copy")
  }

  @Test
  func `a saved change is written once, so a later save does not write it again over another writer`() async {
    let store = InMemorySettingsStore()
    let model = SettingsModel(store: store)
    await model.load()
    model.change(.reversals, to: true)
    await model.save()
    await store.set(.reversals, to: false) // another writer, after the save
    await model.save() // the view's task again, with nothing new changed
    #expect(await !store.isOn(.reversals), "the second save wrote the first change again")
  }

  @Test
  func `two screens over one store each write only the setting they changed`() async {
    let store = InMemorySettingsStore()
    let first = SettingsModel(store: store)
    let second = SettingsModel(store: store)
    await first.load()
    await second.load()
    first.change(.reversals, to: true)
    await first.save()
    second.change(.quickReveal, to: true)
    await second.save()
    #expect(await store.isOn(.reversals), "the second screen's save undid the first screen's change")
    #expect(await store.isOn(.quickReveal))
  }

  @Test
  func `loading writes nothing, nor does the save that the loaded values then trigger`() async {
    let store = ProbeSettingsStore(on: [.reversals])
    let model = SettingsModel(store: store)
    await model.load()
    await model.save() // the view's id-keyed task, fired because the load changed the toggles
    await model.load() // the sheet opens again
    await model.save()
    #expect(store.writes.isEmpty)
  }

  @Test
  func `each time the screen loads, the toggles are disabled until the store has been read`() async {
    let store = ProbeSettingsStore(on: [.quickReveal])
    let model = SettingsModel(store: store)
    store.model = model
    await model.load()
    #expect(store.enabledDuringReads == [false, false], "the first load reads with the toggles disabled")
    #expect(SettingsScreen(model: model).isEnabled)
    await model.load()
    #expect(store.enabledDuringReads == [false, false, false, false], "a reopen reads with the toggles disabled too")
    #expect(SettingsScreen(model: model) == SettingsScreen(reversals: false, quickReveal: true, isEnabled: true))
  }

  @Test
  func `a change not yet saved when the screen reloads is kept, and saved after`() async {
    let store = InMemorySettingsStore()
    let model = SettingsModel(store: store)
    await model.load()
    model.change(.reversals, to: true) // the sheet closes before the save task runs
    await model.load() // and opens again
    #expect(model.reversals, "the reload put back the stored value over the wearer's change")
    await model.save()
    #expect(await store.isOn(.reversals))
  }

  // MARK: Private

  /// A store that records each write, and whether the model's toggles were
  /// enabled at each read. It is isolated to the main actor, like the model,
  /// so it can look at the model while a load is waiting on it.
  @MainActor
  private final class ProbeSettingsStore: SettingsStore {
    // MARK: Lifecycle

    init(on: Set<Setting>) {
      self.on = on
    }

    // MARK: Internal

    /// One write: the setting and the value it was set to.
    struct Write: Equatable {
      let setting: Setting
      let isOn: Bool
    }

    /// The model to look at during each read.
    weak var model: SettingsModel?

    private(set) var writes: [Write] = []
    private(set) var enabledDuringReads: [Bool] = []

    func isOn(_ setting: Setting) -> Bool {
      if let model {
        enabledDuringReads.append(SettingsScreen(model: model).isEnabled)
      }
      return on.contains(setting)
    }

    func set(_ setting: Setting, to isOn: Bool) {
      writes.append(Write(setting: setting, isOn: isOn))
      if isOn {
        on.insert(setting)
      } else {
        on.remove(setting)
      }
    }

    // MARK: Private

    private var on: Set<Setting>
  }
}
