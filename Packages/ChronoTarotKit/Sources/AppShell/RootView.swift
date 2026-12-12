import DecksFeature
import DesignSystem
import DrawFeature
import Foundation
import JournalFeature
public import SwiftUI

/// The app's root: the three areas as pages, side by side, opening on Draw.
///
/// Reference is a placeholder until its epic replaces it.
public struct RootView: View {
  // MARK: Lifecycle

  /// Creates the root view over the objects the composition root built.
  public init(root: CompositionRoot) {
    self.navigation = root.navigation
    self.draw = root.draw
    self.journal = root.journal
    self.settings = root.settings
  }

  // MARK: Public

  public var body: some View {
    // DIAGNOSTIC for #30 on watchOS 27, removed before merge: Draw alone,
    // with no paged TabView around it.
    #if DEBUG
    if ProcessInfo.processInfo.arguments.contains("-ChronoTarotDiagNoPager") {
      page(for: .draw)
    } else {
      pager
    }
    #else
    pager
    #endif
  }

  // MARK: Private

  @Bindable private var navigation: RootModel

  private let draw: DrawModel
  private let journal: JournalModel
  private let settings: SettingsModel

  private var pager: some View {
    TabView(selection: $navigation.selectedArea) {
      ForEach(Area.allCases, id: \.self) { page(for: $0).tag($0) }
    }
    // Paged style exists on watchOS but not on macOS, where `swift test` runs.
    #if os(watchOS)
    .tabViewStyle(.page)
    #endif
    // Reload the journal on every change of page, whenever the platform
    // reports it (docs/SPEC.md 6.1): a draw is saved before the wearer can
    // swipe away from it, so any reload after the swipe begins sees it, and
    // the Journal page never shows a list built before the draw.
    .task(id: navigation.selectedArea) { await journal.load() }
  }

  @ViewBuilder
  private func page(for area: Area) -> some View {
    switch area {
    case .reference:
      Text(area.title)
        .font(Typography.placeholder)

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
