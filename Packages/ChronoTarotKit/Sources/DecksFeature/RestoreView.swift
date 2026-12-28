import DesignSystem
import SwiftUI

/// The button that restores purchases, and under it how the last restore
/// ended (IAP-5): two rows in Settings, and two lines on a deck's page.
struct RestoreView: View {
  /// The decks' state, which holds the one restore.
  let model: DecksModel

  /// The button's identifier for UI tests, which differs between the two
  /// screens because one covers the other.
  let identifier: String

  var body: some View {
    Button(action: model.requestRestore) {
      (model.isRestoring ? SettingsCopy.restoring : .restore)
        .text
        .font(Typography.body)
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity)
    }
    .disabled(!model.canRestore)
    .accessibilityIdentifier(identifier)
    // Centred on a deck's page, as Buy above it is.
    .frame(maxWidth: .infinity)
    if let outcome = model.restoreOutcome {
      DeckPageLine(outcome.copy, color: outcome.isProblem ? Palette.warning : Palette.secondaryText)
    }
  }
}
