/// One of the three areas the wearer swipes between (docs/SPEC.md 6.1).
///
/// The cases are declared in page order, left to right, so `allCases` is the
/// order of the pages.
public enum Area: CaseIterable, Hashable, Sendable {
  case reference
  case draw
  case journal
}
