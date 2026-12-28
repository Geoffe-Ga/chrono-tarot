import DesignSystem
import SwiftUI

/// The button that restores purchases, and above it how the last restore
/// ended (IAP-5): two rows in Settings, and two lines on a deck's page. The
/// button is the last thing on both, so a line below it would come in beyond
/// the screen's edge.
struct RestoreView: View {
  /// The decks' state, which holds the one restore.
  let model: DecksModel

  /// The button's identifier for UI tests, which differs between the two
  /// screens because one covers the other.
  let identifier: String

  var body: some View {
    if let outcome = model.restoreOutcome {
      DeckPageLine(outcome.copy, color: outcome.isProblem ? Palette.warning : Palette.secondaryText)
    }
    Button(action: model.requestRestore) {
      (model.isRestoring ? SettingsCopy.restoring : .restore)
        .text
        .font(Typography.body)
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity)
        .deckLabel(on: .backdrop)
    }
    .disabled(!model.canRestore)
    .accessibilityIdentifier(identifier)
    // Centred on a deck's page, as Buy above it is.
    .frame(maxWidth: .infinity)
  }
}
