public import Foundation

/// Where the journal is kept: one place the watch app opens to read and
/// write, and the widget extension only to read (docs/SPEC.md 5,
/// docs/adr/0024, docs/adr/0033). Both name it here, so they cannot drift.
public enum JournalLocation {
  /// The App Group the watch app, its widget extension and its intents
  /// share (owner ruling on #37, 2026-12-12). It must match both targets'
  /// entitlements, which App/project.yml sets as
  /// `group.$(CHRONOTAROT_BUNDLE_ID)`; scripts/xcodeproj/check.py fails the
  /// gate when they differ. Its defaults hold the settings.
  public static let appGroup = "group.com.creekmasons.ChronoTarot"

  /// The directory of the App Group's `container` that holds the store.
  public static func directory(inContainer container: URL) -> URL {
    container.appending(path: "Library/Application Support", directoryHint: .isDirectory)
  }
}
