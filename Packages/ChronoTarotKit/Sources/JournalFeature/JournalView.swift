import DesignSystem
public import SwiftUI

/// The Journal area: a plain list of saved draws, newest first.
///
/// A placeholder layout for the tracer. Day groups, thumbnails and entry
/// detail arrive in Epic 5. The view does not load by itself: AppShell asks
/// the model to load whenever the wearer navigates and whenever a draw is
/// saved.
public struct JournalView: View {
  // MARK: Lifecycle

  /// Creates the view over its model.
  public init(model: JournalModel) {
    self.model = model
  }

  // MARK: Public

  public var body: some View {
    List {
      if model.loadFailed {
        Text("The journal could not be opened")
          .font(Typography.caption)
          .foregroundStyle(Palette.warning)
      } else if model.entries.isEmpty {
        Text("Draw a card and it appears here")
          .font(Typography.body)
          .foregroundStyle(Palette.secondaryText)
          .accessibilityIdentifier("journal.empty")
      }
      ForEach(model.entries) { JournalRow(entry: $0) }
    }
    // One identifier for the page in every state, so a UI test can tell it
    // has reached the Journal whatever the journal holds.
    .accessibilityElement(children: .contain)
    .accessibilityIdentifier("journal.page")
  }

  // MARK: Private

  private let model: JournalModel
}
