// MARK: - ManifestRules

/// The rules of docs/SPEC.md 8.5 about the manifest itself: preview cards,
/// the product identifier, provenance, and theme contrast.
///
/// Decoding already rejects an unknown preview card, a premium deck with no
/// product identifier, a free deck with one, and a missing provenance record.
/// These rules catch what is well formed but empty or unreadable.
enum ManifestRules {
  // MARK: Internal

  static func violations(of manifest: DeckManifest) -> [DeckViolation] {
    var found: [DeckViolation] = []
    if manifest.previewCards.isEmpty {
      found.append(.noPreviewCards)
    }
    if case let .premium(productID) = manifest.access, productID.isBlank {
      found.append(.blankProductID)
    }
    found += ProvenanceField.allCases
      .filter { manifest.provenance[$0].isBlank }
      .map(DeckViolation.blankProvenance)
    return found + contrast(of: manifest.theme)
  }

  // MARK: Private

  /// Each gradient stop the accent falls below the minimum against (ADR-0014).
  private static func contrast(of theme: DeckTheme) -> [DeckViolation] {
    theme.gradient
      .indices
      .filter { Contrast.isBelowAccentMinimum(Contrast.ratio(theme.accent, theme.gradient[$0])) }
      .map { .lowAccentContrast(gradientStop: $0) }
  }
}

extension DeckProvenance {
  /// The text of one field.
  subscript(field: ProvenanceField) -> String {
    switch field {
    case .work: work
    case .source: source
    case .rights: rights
    }
  }
}
