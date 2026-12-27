public import Foundation

/// The one-time copy of the settings from the defaults they used to live in
/// into the App Group's (DATA-5, docs/adr/0020, docs/adr/0024).
///
/// It copies every ``Setting``, every ``SettingList`` (docs/adr/0022) and
/// every ``SettingChoice`` (docs/adr/0030) that the old defaults hold and the
/// new ones do not, then writes
/// ``doneKey`` into the new defaults, so it never runs again. It never
/// removes anything from the old defaults, and never overwrites a value the
/// new defaults already hold.
///
/// For the settings it reads only what each suite has stored on disk, its
/// persistent domain, never what a launch argument says: a UI test pins
/// every setting with `-<key> NO` (QE-8), and copying a pin would store it
/// for every later launch. The marker is read as the new defaults answer
/// it, from any domain, since it is the only thing the copy asks of them
/// before deciding to run.
public enum SettingsMigration {
  /// The key, in the new defaults, that says the copy has been made. No
  /// ``Setting``, ``SettingList`` or ``SettingChoice`` may use it.
  public static let doneKey = "settingsCopiedFromStandardDefaults"

  /// The keys the copy carries: every setting's, every list's and every
  /// choice's.
  public static var keys: [String] {
    Setting.allCases.map(\.rawValue) + SettingList.allCases.map(\.rawValue)
      + SettingChoice.allCases.map(\.rawValue)
  }

  /// Copies the settings from `source`, whose domain is `sourceDomain`, into
  /// `destination`, whose domain is `destinationDomain`, unless that has been
  /// done before.
  ///
  /// - Returns: the keys copied, in the order of ``keys``. Empty when the
  ///   copy was made before, or when there was nothing to copy.
  @discardableResult
  public static func copyOnce(
    from source: UserDefaults,
    domain sourceDomain: String,
    to destination: UserDefaults,
    domain destinationDomain: String,
  ) -> [String] {
    guard destination.object(forKey: doneKey) == nil else {
      return []
    }

    let present = destination.persistentDomain(forName: destinationDomain) ?? [:]
    let stored = source.persistentDomain(forName: sourceDomain) ?? [:]
    var copied: [String] = []
    for key in keys where present[key] == nil {
      guard let value = stored[key] else {
        continue
      }

      destination.set(value, forKey: key)
      copied.append(key)
    }
    destination.set(true, forKey: doneKey)
    return copied
  }
}
