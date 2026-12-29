import DesignSystem
import Settings
public import SwiftUI

/// Settings (FR-SET-1): the reversals and quick reveal toggles, both off on
/// a first launch, and below them the decks, of which the wearer chooses the
/// active one (FR-DECK-1, FR-DECK-2). A deck they do not own opens a page of
/// its own (FR-DECK-3), and Restore Purchases ends them (IAP-5). About is the
/// last row and opens a page too. Draw presents Settings as a sheet from its
/// gear.
///
/// Every word comes from DecksFeature's String Catalog through
/// `SettingsCopy` (NFR-7, docs/adr/0019).
public struct SettingsView: View {
  // MARK: Lifecycle

  /// Creates the view over the settings' model, the decks' and About's.
  public init(model: SettingsModel, decks: DecksModel, about: AboutModel) {
    self.model = model
    self.decks = decks
    self.about = about
  }

  // MARK: Public

  public var body: some View {
    NavigationStack {
      // On each page, not on the stack, whose close button would otherwise
      // take the tint (docs/adr/0040).
      settings
        .deckLook(look)
        .navigationDestination(item: $decks.openedDeckID) { _ in DeckPageView(model: decks).deckLook(look) }
        .navigationDestination(isPresented: $about.isOpen) { AboutView(model: about).deckLook(look) }
    }
    // On the stack rather than the list, so they run on while a deck's page
    // covers it.
    //
    // Loads what the store holds each time the screen appears, and writes
    // each change the wearer makes back as it is made, both in the view's
    // tasks (ARCH-8). The save task also runs as the screen appears and
    // after each load, and then writes nothing: nothing has changed (#125).
    .task { await model.load() }
    .task(id: SettingsScreen(model: model)) { await model.save() }
    // Reads the decks each time the screen appears, and writes a choice of
    // deck as it is made, in tasks of their own, so neither waits for the
    // settings.
    .task { await decks.load() }
    .task(id: decks.choicesAsked) { await decks.completeChoice() }
    .task(id: decks.purchasesAsked) { await decks.completePurchase() }
    .task(id: decks.restoresAsked) { await decks.completeRestore() }
    .onAppear { decks.openOnList() }
    .onAppear { about.openOnList() }
    .onDisappear { decks.dropUnbegunRequests() }
    // A purchase plays the system's success or failure as the page says how
    // it ended (UX-5). One cancelled, or waiting for approval, plays nothing.
    .sensoryFeedback(Haptics.saved, trigger: decks.purchasesMade)
    .sensoryFeedback(Haptics.failed, trigger: decks.purchaseFailures)
    // So does a restore. One that finds nothing, or is cancelled, plays
    // nothing.
    .sensoryFeedback(Haptics.saved, trigger: decks.restoresMade)
    .sensoryFeedback(Haptics.failed, trigger: decks.restoreFailures)
  }

  // MARK: Internal

  /// The toggle for `setting`: it shows the model's value, and a flip goes
  /// through `SettingsModel.change(_:to:)`, so the model knows to save it.
  func toggle(_ setting: Setting) -> Binding<Bool> {
    Binding { [model] in
      model.isOn(setting)
    } set: { [model] isOn in
      model.change(setting, to: isOn)
    }
  }

  // MARK: Private

  @Environment(\.deckLook) private var look

  @Bindable private var decks: DecksModel
  @Bindable private var about: AboutModel

  private let model: SettingsModel

  /// The switches, the decks below them, and About.
  private var settings: some View {
    List {
      Section {
        Toggle(isOn: toggle(.reversals)) { SettingsCopy.reversals.text.font(Typography.body) }
          .accessibilityHint(SettingsCopy.reversalsHint.text)
          .accessibilityIdentifier("settings.reversals")
        Toggle(isOn: toggle(.quickReveal)) { SettingsCopy.quickReveal.text.font(Typography.body) }
          .accessibilityHint(SettingsCopy.quickRevealHint.text)
          .accessibilityIdentifier("settings.quickReveal")
      } header: {
        SettingsCopy.title
          .text
          .font(Typography.heading)
          .accessibilityAddTraits(.isHeader)
      }
      .disabled(!SettingsScreen(model: model).isEnabled)
      DecksSection(model: decks)
      AboutRow(open: about.open)
    }
    .reveals(decks.endingLine(on: nil), after: decks.endings, isRow: true)
    .accessibilityIdentifier("settings")
  }
}
