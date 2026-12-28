import Foundation
import Testing
import TestSupport

/// Reads the code the app ships, so a word written in a view and not in its
/// module's String Catalog fails the gate (NFR-7, docs/adr/0019). Each
/// module's copy tests hold its catalog to the keys its code uses; this holds
/// the code to the catalogs.
struct CatalogRuleTests {
  // MARK: Internal

  @Test
  func `no shipped code shows or speaks words that are not in a catalog`() throws {
    let modules = try Self.modules()
    try #require(modules.contains("Packages/ChronoTarotKit/Sources/DecksFeature"), "the modules are looked for here")
    var read = 0
    for module in modules {
      let keys = try Self.keys(of: module)
      for file in try Self.swiftFiles(in: module) {
        let source = try String(contentsOf: Repository.root.appending(path: "\(module)/\(file)"), encoding: .utf8)
        let offenders = CatalogRule.offenders(in: source, keys: keys)
        #expect(offenders.isEmpty, "\(module)/\(file) should read these from its String Catalog: \(offenders)")
        read += 1
      }
    }
    #expect(read > 150, "the sources are where they are looked for")
  }

  @Test(arguments: [
    #"Text("Settings")"#,
    #"Text(verbatim: "Settings")"#,
    "Text(\n  \"Settings\",\n)",
    #"Text(isOn ? "Settings" : other)"#,
    #"Text(isOn ? other : "Settings")"#,
    #"Text("Settings \(count(of: "x"))")"#,
    #"Button("Settings", systemImage: "gear") { open() }"#,
    #"view.navigationTitle("Settings")"#,
    #"view.accessibilityLabel(Text(verbatim: "Settings"))"#,
    #"let title = "Two words""#,
    #"model.show("Two words")"#,
    #"LocalizedStringResource("Settings")"#,
    #"LocalizedStringResource("no.such.key", defaultValue: "Settings")"#,
    #"String(localized: "Settings")"#,
    "#if DEBUG\nlet a = 1\n#else\nText(\"Settings\")\n#endif",
    "#if os(watchOS)\nlet a = 1\n#else\nText(\"Settings\")\n#endif",
    "#Preview {\n  Text(\"Seen\")\n}\nText(\"Settings\")",
  ])
  func `words written in the code are found`(source: String) {
    #expect(CatalogRule.offenders(in: source, keys: ["a.key"]).count == 1, "\(source)")
  }

  @Test(arguments: [
    #"Text(verbatim: name)"#,
    #"Text("\(first) · \(second)")"#,
    #"Text(LocalizedStringKey(rawValue), bundle: bundle)"#,
    #"Label { text } icon: { Image(systemName: "gear") }"#,
    #"Button(role: .cancel) { model.log("closed") }"#,
    #"view.accessibilityIdentifier("settings.reversals")"#,
    #"LocalizedStringResource("a.key", defaultValue: "Two words")"#,
    #"Self.logger.error("The deck failed: \(reason)")"#,
    #"let key = "a.key" // Two words, "Two words""#,
    "#if DEBUG\nText(\"Two words\")\n#endif",
    "#Preview(\"Two words\") {\n  Text(\"Two words\")\n}",
  ])
  func `names, keys, the log and what Release leaves out are not words`(source: String) {
    #expect(CatalogRule.offenders(in: source, keys: ["a.key"]).isEmpty, "\(source)")
  }

  // MARK: Private

  /// The directories of what the app ships: the package's modules but for
  /// the tests' doubles, the watch app and the widget extension.
  private static func modules() throws -> [String] {
    let sources = "Packages/ChronoTarotKit/Sources"
    let names = try FileManager.default.contentsOfDirectory(atPath: Repository.root.appending(path: sources).path)
    return names.filter { $0 != "TestSupport" && !$0.hasPrefix(".") }.sorted().map { "\(sources)/\($0)" }
      + ["App/ChronoTarot Watch App", "App/ChronoTarot Widgets"]
  }

  private static func swiftFiles(in directory: String) throws -> [String] {
    try FileManager.default
      .subpathsOfDirectory(atPath: Repository.root.appending(path: directory).path)
      .filter { $0.hasSuffix(".swift") }
  }

  /// The keys of the catalog in `directory`, or none if it has none.
  private static func keys(of directory: String) throws -> Set<String> {
    let catalog = Repository.root.appending(path: "\(directory)/Localizable.xcstrings")
    guard FileManager.default.fileExists(atPath: catalog.path) else {
      return []
    }

    let json = try JSONSerialization.jsonObject(with: Data(contentsOf: catalog)) as? [String: Any]
    return try Set(#require(json?["strings"] as? [String: Any]).keys)
  }
}
