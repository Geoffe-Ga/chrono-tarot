import DesignSystem
import SwiftUI
import TarotCore

/// The cards a search found, best first (FR-REF-5), or a line saying none
/// match. It is a list either way, so the search field stays above it.
struct ReferenceSearchResults: View {
  /// The results, best first.
  let results: [ReferenceSearchResult]

  /// Opens a card's detail.
  let open: @MainActor (CardPosition) -> Void

  var body: some View {
    List {
      if results.isEmpty {
        ReferenceCopy.noResults
          .text
          .font(Typography.body)
          .foregroundStyle(Palette.secondaryText)
          .accessibilityIdentifier("reference.search.empty")
      } else {
        ForEach(results) { ReferenceSearchResultRow(result: $0, open: open) }
      }
    }
    .accessibilityIdentifier("reference.search.results")
  }
}
