import DeckLibrary
import DesignSystem
import SwiftUI

/// Whose art one deck carries: its name, the work, and where the scans came
/// from, in the words of its manifest (REL-6). VoiceOver reads the name as a
/// heading, so the wearer can step from deck to deck.
///
/// A web address in the source is plain text, not a link: watchOS has no
/// browser to open one in. It wraps wherever the line ends.
struct DeckCreditsView: View {
  // MARK: Internal

  let deck: DeckAttribution

  var body: some View {
    line(deck.name, part: "name")
      .font(Typography.body)
      .foregroundStyle(Palette.primaryText)
      .accessibilityAddTraits(.isHeader)
    line(deck.work, part: "work")
      .font(Typography.caption)
      .foregroundStyle(Palette.secondaryText)
    line(deck.source, part: "source")
      .font(Typography.caption)
      .foregroundStyle(Palette.secondaryText)
  }

  // MARK: Private

  private func line(_ text: String, part: String) -> some View {
    Text(verbatim: text)
      .fixedSize(horizontal: false, vertical: true)
      .accessibilityIdentifier("about.deck.\(deck.id).\(part)")
  }
}
