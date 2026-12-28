import DecksFeature
import DesignSystem
import DrawFeature
import JournalFeature
import ReferenceFeature
public import SwiftUI

/// The app's root: the three areas as pages, side by side, opening on Draw.
public struct RootView: View {
  // MARK: Lifecycle

  /// Creates the root view over the objects the composition root built.
  public init(root: CompositionRoot) {
    self.root = root
    self.navigation = root.navigation
    self.draw = root.draw
    self.reference = root.reference
    self.journal = root.journal
    self.settings = root.settings
    self.decks = root.decks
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
    // Every area wears the active deck's look, from this one value (DS-6,
    // docs/adr/0040). Draw wears its shown card's in place of it.
    .deckLook(draw.interfaceLook)
    // Reload the journal on every change of page and on every draw saved
    // (docs/SPEC.md 6.1). The wearer can swipe away while a draw is still
    // being saved, and the platform may report the swipe before the save
    // ends, so a reload on the page alone could read the journal too early.
    // Keyed on both, the Journal reloads once more when the save lands, and
    // nothing depends on when the swipe is reported. A key change cancels the
    // last load, which then changes nothing (`JournalModel.load()`). The
    // decks are read only while the Journal is on screen, which
    // `CompositionRoot.reloadJournal()` decides, and tests.
    .task(id: root.journalReloadKey) { await root.reloadJournal() }
    // At launch, on every change of page, on each Retry of Reference and
    // when the active deck changes, which Draw and Reference are then told:
    // Draw's gradient freezes while another page is on screen (re: #134), and
    // Reference loads its deck only while its page is on screen, never for a
    // neighbouring page the paged view built early. Both are decided in
    // `CompositionRoot.pageChanged()`, which is tested; this is its only
    // caller.
    .task(id: root.pageKey) { await root.pageChanged() }
    // For as long as the app runs, a purchase, a restore or a refund updates
    // the decks (docs/adr/0030).
    .task { await root.followEntitlements() }
    // And a new day, zone or clock brings back the invitation to draw the
    // card of the day (docs/adr/0032).
    .task { await root.followDays() }
    // So does coming back to the front, for a day that turned meanwhile.
    .task(id: scenePhase) { await root.activityChanged(isActive: scenePhase == .active) }
    // A tap on the card-of-the-day widget opens its card, or Draw
    // (docs/adr/0033). The link is followed in a task, so it is structured.
    .onOpenURL { root.open($0) }
    .task(id: navigation.linksOpened) { await root.followLink() }
    // Over every page, the wearer is told once that the deck they chose is
    // gone (IAP-4, docs/adr/0039).
    .modifier(LostDeckAlert(root: root))
    // A Debug build launched by a UI test with
    // `-ChronoTarotUITestReduceMotion` turns Reduce Motion on for every page,
    // through the environment the features read (QE-8, UX-2). The
    // composition root read the argument once, at launch.
    #if DEBUG
    .modifier(ReduceMotionLaunch(isOn: root.reducesMotion))
    #endif
  }

  // MARK: Private

  @Environment(\.scenePhase) private var scenePhase

  @Bindable private var navigation: RootModel

  private let root: CompositionRoot
  private let draw: DrawModel
  private let reference: ReferenceModel
  private let journal: JournalModel
  private let settings: SettingsModel
  private let decks: DecksModel

  @ViewBuilder
  private func page(for area: Area) -> some View {
    switch area {
    case .reference:
      ReferenceView(model: reference)

    case .draw:
      // Draw presents Settings from its gear and the note editor over card
      // detail; the screens are DecksFeature's and JournalFeature's, so they
      // are handed in here (ARCH-1, docs/adr/0026).
      DrawView(model: draw) {
        SettingsView(model: settings, decks: decks, about: root.about)
      } noteEditor: { target, saved in
        NoteEditorScreen(model: root.noteEditor(for: target, saved: saved))
      }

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

#Preview("The largest text size") {
  RootView(root: CompositionRoot.live())
    .dynamicTypeSize(.accessibility5)
}
