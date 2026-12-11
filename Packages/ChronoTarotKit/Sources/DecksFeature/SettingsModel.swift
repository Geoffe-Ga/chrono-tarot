public import Observation
public import Settings

/// The Settings screen's state: reversals and quick reveal (FR-SET-1).
///
/// It loads what the store holds when the screen appears, and the view
/// writes each change back with `save()` from a task keyed on the toggles
/// (ARCH-8). The draw service and Draw read the store on every draw, so a
/// change applies from the next draw, with no relaunch.
@MainActor
@Observable
public final class SettingsModel {
  // MARK: Lifecycle

  /// A model over `store`, with both toggles off until it loads.
  public init(store: any SettingsStore) {
    self.store = store
  }

  // MARK: Public

  /// Whether draws may come up reversed.
  public var reversals = false

  /// Whether a drawn card shows at once, with no turn.
  public var quickReveal = false

  /// Whether the toggles show what the store holds yet. Until they do they
  /// are disabled, and nothing is saved, so a toggle still at its starting
  /// value can never turn a stored setting off.
  public private(set) var isLoaded = false

  /// Reads both settings from the store.
  public func load() async {
    reversals = await store.isOn(.reversals)
    quickReveal = await store.isOn(.quickReveal)
    isLoaded = true
  }

  /// Writes both toggles to the store, once they have loaded. Only the two
  /// settings this screen shows are written.
  public func save() async {
    guard isLoaded else {
      return
    }

    await store.set(.reversals, to: reversals)
    await store.set(.quickReveal, to: quickReveal)
  }

  // MARK: Private

  private let store: any SettingsStore
}
