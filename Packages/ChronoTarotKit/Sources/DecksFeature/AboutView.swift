import DesignSystem
import SwiftUI

/// About (FR-SET-1): the app's version, what it is for (docs/SPEC.md 6.6),
/// that every draw is a fresh shuffle (docs/adr/0003), what it does with the
/// wearer's data (NFR-5), and whose art its decks carry (REL-6). The credits
/// come last, because they are the longest and grow with each deck.
///
/// It scrolls and never truncates (A11Y-2).
struct AboutView: View {
  // MARK: Internal

  /// About's state.
  let model: AboutModel

  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: Spacing.medium) {
        content
      }
      .frame(maxWidth: .infinity, alignment: .leading)
      .padding(.horizontal, Spacing.small)
    }
    .accessibilityIdentifier("about.page")
    .task { await model.load() }
  }

  /// What the screen shows as the model stands.
  @ViewBuilder
  var content: some View {
    heading(.aboutTitle)
    if let version = model.versionLine {
      Text(verbatim: version)
        .font(Typography.caption)
        .foregroundStyle(Palette.secondaryText)
        .fixedSize(horizontal: false, vertical: true)
        .accessibilityIdentifier(SettingsCopy.aboutVersion.rawValue)
    }
    DeckPageLine(.aboutPurpose)
    DeckPageLine(.aboutShuffle)
    heading(.aboutPrivacyTitle)
    DeckPageLine(.aboutPrivacy)
    heading(.aboutArtTitle)
    switch model.credits {
    case .loading:
      ProgressView().frame(maxWidth: .infinity)

    case .failed:
      DeckPageLine(.aboutArtFailed, color: Palette.warning)

    case let .ready(decks):
      ForEach(decks) { DeckCreditsView(deck: $0) }
    }
  }

  // MARK: Private

  private func heading(_ copy: SettingsCopy) -> some View {
    copy.text
      .font(Typography.heading)
      .foregroundStyle(Palette.primaryText)
      .fixedSize(horizontal: false, vertical: true)
      .accessibilityAddTraits(.isHeader)
      .accessibilityIdentifier(copy.rawValue)
  }
}
