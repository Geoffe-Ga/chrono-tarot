import Foundation

/// Every line AppShell's intents say, by its key in AppShell's own String
/// Catalog, `Localizable.xcstrings` (NFR-7, docs/adr/0019).
///
/// A test checks that each line is in the catalog, and that the catalog
/// holds nothing else.
enum AppShellCopy: String, CaseIterable {
  /// The "Draw a card" intent's name, as Shortcuts and Siri show it (FR-SYS-1).
  case drawCardTitle = "intent.drawCard.title"

  /// What the stub "Draw a card" intent answers until #51 makes it draw.
  case drawCardAnswer = "intent.drawCard.answer"

  // MARK: Internal

  /// The bundle that holds AppShell's String Catalog.
  static var bundle: Bundle {
    .module
  }

  /// The same bundle, as a localized string resource names it.
  static var bundleDescription: LocalizedStringResource.BundleDescription {
    .atURL(bundle.bundleURL)
  }
}
