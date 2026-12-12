import DesignSystem
import SwiftUI

/// One meaning under the heading that names its orientation, then its
/// keywords as chips, if it has any, on the detail page Reference shares
/// with Draw.
///
/// The section is one accessibility container, so its identifier names the
/// section and is not handed down to the texts inside it.
struct ReferenceMeaningSection: View {
  /// The meaning shown.
  let meaning: ReferenceMeaning

  var body: some View {
    CardMeaning(heading: meaning.heading.text, text: meaning.text, keywords: meaning.keywords)
      .accessibilityElement(children: .contain)
      .accessibilityIdentifier(meaning.identifier)
  }
}
