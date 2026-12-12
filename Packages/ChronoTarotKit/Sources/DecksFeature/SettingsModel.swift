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
  /// read earlier can never overwrite a stored setting. Each load clears it,
  /// and only the newest load sets it again, once it has read the store.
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
  ///
  /// The screen loads each time it appears, so a quick dismiss and reopen can
  /// overlap two loads (#142). Only the newest load shows what it read and
  /// enables the toggles: an older one stops at its next read, so it can
  /// neither enable the toggles while the newer one still reads nor put back
  /// a value older than the newer one's.
  public func load() async {
    loads &+= 1
    let load = loads
    isLoaded = false
    for setting in Self.shown {
      let stored = await store.isOn(setting)
      // Both checked after the read returns, not before it was asked for:
      // while it was waited on, a newer load may have begun.
      guard load == loads else {
        return
      }

      if !changed.contains(setting) {
        show(setting, isOn: stored)
      }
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
  ///
  /// A setting stays changed until its write has returned (#142): if the
  /// save is cancelled first, as SwiftUI cancels the view's save task when
  /// the toggles change again, a store that honoured the cancellation may
  /// have dropped the write, so the next save writes it. So does a toggle
  /// flipped again while its write was waited on.
  public func save() async {
    for setting in Self.shown where changed.contains(setting) {
      let isOn = on.contains(setting)
      await store.set(setting, to: isOn)
      if !Task.isCancelled, on.contains(setting) == isOn {
        changed.remove(setting)
      }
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

  /// How many loads have begun. A load whose number is no longer the latest
  /// has been overtaken, and stops.
  private var loads = 0

  private func show(_ setting: Setting, isOn: Bool) {
    if isOn {
      on.insert(setting)
    } else {
      on.remove(setting)
    }
  }
}
