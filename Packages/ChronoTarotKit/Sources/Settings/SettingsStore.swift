/// Where settings live. The draw service, Draw and the Settings screen read
/// and write them through this protocol, never through `UserDefaults`
/// (ARCH-2, DATA-5).
///
/// Each setting is read and written on its own, so two screens that change
/// different settings never overwrite each other's.
public protocol SettingsStore: Sendable {
  /// Whether `setting` is on. Off when nothing is stored.
  func isOn(_ setting: Setting) async -> Bool

  /// Turns `setting` on or off, from now on.
  func set(_ setting: Setting, to isOn: Bool) async
}
