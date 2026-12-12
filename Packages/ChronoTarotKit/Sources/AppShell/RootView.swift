import DecksFeature
import DesignSystem
import DrawFeature
import JournalFeature
public import SwiftUI

/// The app's root: the three areas as pages, side by side, opening on Draw.
///
/// Reference is a placeholder until its epic replaces it.
public struct RootView: View {
  // MARK: Lifecycle

  /// Creates the root view over the objects the composition root built.
  public init(root: CompositionRoot) {
    self.root = root
    self.navigation = root.navigation
    self.draw = root.draw
    self.journal = root.journal
    self.settings = root.settings
  }

  // MARK: Public

  public var body: some View {
    TabView(selection: $navigation.selectedArea) {
      ForEach(Area.allCases, id: \.self) { page(for: $0).tag($0) }
    }
    // Paged style exists on watchOS but not on macOS, where `swift test` runs.
    #if os(watchOS)
    .tabViewStyle(.page)
    #endif
    // Reload the journal on every change of page and on every draw saved
    // (docs/SPEC.md 6.1). The wearer can swipe away while a draw is still
    // being saved, and the platform may report the swipe before the save
    // ends, so a reload on the page alone could read the journal too early.
    // Keyed on both, the Journal reloads once more when the save lands, and
    // nothing depends on when the swipe is reported. A key change cancels the
    // last load, which then changes nothing (`JournalModel.load()`).
    .task(id: root.journalReloadKey) { await journal.load() }
    // Draw's gradient rests while another page is on screen (re: #134).
    .onChange(of: navigation.selectedArea, initial: true) { root.notePage() }
  }

  // MARK: Private

  @Bindable private var navigation: RootModel

  private let root: CompositionRoot
  private let draw: DrawModel
  private let journal: JournalModel
  private let settings: SettingsModel

  @ViewBuilder
  private func page(for area: Area) -> some View {
    switch area {
    case .reference:
      Text(area.title)
        .font(Typography.placeholder)
        .accessibilityIdentifier("reference.placeholder")

    case .draw:
      // Draw presents Settings from its gear; the screen is DecksFeature's,
      // so it is handed in here (ARCH-1).
      DrawView(model: draw) { SettingsView(model: settings) }

    case .journal:
      JournalView(model: journal)
    }
  }
}

#Preview {
  RootView(root: CompositionRoot.live())
}

#Preview("Always On") {
  RootView(root: CompositionRoot.live())
    .environment(\.isLuminanceReduced, true)
}
