public import Observation
public import Settings

/// The Settings screen's state: reversals and quick reveal (FR-SET-1).
///
/// It loads what the store holds each time the screen appears. A toggle
/// changes through `change(_:to:)`, and the view writes the change back with
/// `save()` from a task keyed on the toggles (ARCH-8). Only the settings the
/// wearer changed are written, each on its own, so reopening the screen or
/// loading it writes nothing, and another writer's newer value of any
/// setting survives (#125). The draw service and Draw read the store on
/// every draw, so a change applies from the next draw, with no relaunch.
@MainActor
@Observable
public final class SettingsModel {
  // MARK: Lifecycle

  /// A model over `store`, with both toggles off until it loads.
  public init(store: any SettingsStore) {
    self.store = store
  }

  // MARK: Public

  /// Whether the toggles show what the store holds yet. Until they do they
  /// are disabled, and a change is ignored, so a toggle still at a value
  /// read earlier can never overwrite a stored setting. Each load clears it
  /// until that load has read the store.
  public private(set) var isLoaded = false

  /// Whether draws may come up reversed.
  public var reversals: Bool {
    on.contains(.reversals)
  }

  /// Whether a drawn card shows at once, with no turn.
  public var quickReveal: Bool {
    on.contains(.quickReveal)
  }

  /// Reads the settings the screen shows from the store, and writes nothing.
  /// A change the wearer made that is not saved yet is kept, not overwritten
  /// by the stored value.
  public func load() async {
    isLoaded = false
    // `change(_:to:)` is ignored until the load ends, so `changed` cannot
    // grow while a read is waited on.
    for setting in Self.shown where !changed.contains(setting) {
      await show(setting, isOn: store.isOn(setting))
    }
    isLoaded = true
  }

  /// Whether the toggle for `setting` is on. Off for a setting the screen
  /// does not show.
  public func isOn(_ setting: Setting) -> Bool {
    on.contains(setting)
  }

  /// The wearer turns `setting` on or off. Ignored until the screen has
  /// loaded, and for a setting the screen does not show.
  public func change(_ setting: Setting, to isOn: Bool) {
    guard isLoaded, Self.shown.contains(setting) else {
      return
    }

    show(setting, isOn: isOn)
    changed.insert(setting)
  }

  /// Writes each setting the wearer changed since the last save, and only
  /// those, so it never writes back a value this screen merely read.
  public func save() async {
    let pending = Self.shown.filter(changed.contains)
    changed.subtract(pending)
    for setting in pending {
      await store.set(setting, to: on.contains(setting))
    }
  }

  // MARK: Private

  /// The settings this screen shows, in the order it reads them.
  private static let shown: [Setting] = [.reversals, .quickReveal]

  private let store: any SettingsStore

  /// The shown settings whose toggles are on.
  private var on: Set<Setting> = []

  /// The settings the wearer changed that are not saved yet.
  private var changed: Set<Setting> = []

  private func show(_ setting: Setting, isOn: Bool) {
    if isOn {
      on.insert(setting)
    } else {
      on.remove(setting)
    }
  }
}
