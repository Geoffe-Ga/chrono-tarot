/// What keeps the app's words in its String Catalogs (NFR-7, docs/adr/0019):
/// no literal in shipped code is shown or spoken as written.
enum CatalogRule {
  // MARK: Internal

  /// The literals in `source` that break the rule, in a module or target
  /// whose catalog has `keys`.
  static func offenders(in source: String, keys: Set<String>) -> [String] {
    SwiftLiteralScanner.shippedLiterals(in: source)
      .filter { breaks($0, keys: keys) }
      .map(\.text)
  }

  // MARK: Private

  /// The calls that put a literal among their arguments on screen, or have
  /// VoiceOver or the system say it.
  private static let shown: Set = [
    "Text", "Label", "Button", "Toggle", "Section", "TextField", "SecureField", "Picker", "Stepper", "Slider",
    "Gauge", "ProgressView", "NavigationLink", "Link", "Menu", "LabeledContent", "ContentUnavailableView",
    "GroupBox", "DisclosureGroup", "LocalizedStringKey", "navigationTitle", "accessibilityLabel",
    "accessibilityHint", "accessibilityValue", "accessibilityAction", "accessibilityCustomContent", "alert",
    "confirmationDialog", "searchable", "help", "badge", "configurationDisplayName", "description",
    "DisplayRepresentation", "TypeDisplayRepresentation", "IntentDialog", "IntentDescription", "Parameter",
    "announcement",
  ]

  /// The labels of arguments that name a picture or a table, not words.
  private static let names: Set = ["systemImage", "systemName", "systemImageName", "image", "table", "tableName"]

  /// The calls whose first argument is a key in a catalog.
  private static let lookups: Set = ["LocalizedStringResource", "localizedString", "NSLocalizedString"]

  /// The calls a phrase may be written in: the log, the names of directories,
  /// and the App Shortcuts' phrases, which Siri needs in the source and
  /// `ChronoTarotShortcutsTests` checks against their own catalog
  /// (docs/adr/0031).
  private static let unshown: Set = [
    "debug", "info", "notice", "warning", "error", "fault", "reporting", "appending", "AppShortcut",
  ]

  private static func breaks(_ literal: SwiftLiteral, keys: Set<String>) -> Bool {
    guard literal.hasWords, !names.contains(literal.label ?? "") else {
      return false
    }

    let call = literal.call ?? ""
    if lookups.contains(call) || (call == "String" && literal.label == "localized") {
      // The English beside a key is the catalog's, which each module's copy
      // tests pin.
      return literal.label != "defaultValue" && !keys.contains(literal.text)
    }
    return shown.contains(call) || (literal.isPhrase && !unshown.contains(call))
  }
}
