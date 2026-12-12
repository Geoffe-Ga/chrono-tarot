/// Where list settings live, beside the switches of ``SettingsStore``
/// (DATA-5, docs/adr/0022). Reference keeps its recently viewed cards through
/// it, and depends on this protocol alone, so it can never read a switch such
/// as reversals (ADR-0003).
///
/// A list is read and written whole: it is small, and one screen owns it.
public protocol ListSettingsStore: Sendable {
  /// The strings stored for `list`, in order. Empty when nothing is stored,
  /// or when what is stored is not a list of strings.
  func list(_ list: SettingList) async -> [String]

  /// Replaces what is stored for `list` with `values`, from now on.
  func set(_ list: SettingList, to values: [String]) async
}
