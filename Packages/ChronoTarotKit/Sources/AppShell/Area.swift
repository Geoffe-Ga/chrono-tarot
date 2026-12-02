import Foundation

/// One of the three areas the wearer swipes between (docs/SPEC.md 6.1).
///
/// The cases are declared in page order, left to right, so `allCases` is the
/// order of the pages.
public enum Area: CaseIterable, Hashable, Sendable {
  case reference
  case draw
  case journal

  // MARK: Internal

  /// The area's name, shown on its placeholder page.
  var title: LocalizedStringResource {
    switch self {
    case .draw: "Draw"
    case .journal: "Journal"
    case .reference: "Reference"
    }
  }
}
