import Settings
import TestSupport

/// A store of lists whose writes a test holds, and which counts its reads.
actor HeldListStore: ListSettingsStore {
  // MARK: Lifecycle

  /// A store that holds `stored`.
  init(stored: [String] = []) {
    self.stored = stored
  }

  // MARK: Internal

  /// Every list written, in order.
  private(set) var written: [[String]] = []

  /// How many times a list was read.
  private(set) var readCount = 0

  /// Whether a write is being held.
  var isHeld: Bool {
    gate.isHeld
  }

  func list(_: SettingList) -> [String] {
    readCount += 1
    return written.last ?? stored
  }

  func set(_: SettingList, to values: [String]) async {
    await gate.hold()
    written.append(values)
  }

  /// Lets every write through, the held one first.
  func open() {
    gate.open()
  }

  // MARK: Private

  private let stored: [String]
  private let gate = Gate()
}
