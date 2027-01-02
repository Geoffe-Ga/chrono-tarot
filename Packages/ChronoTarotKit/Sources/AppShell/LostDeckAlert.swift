import DrawFeature
import SwiftUI

/// The alert that tells the wearer the deck they chose is gone, over whichever
/// page shows, and the tasks that decide when (IAP-4, docs/adr/0039).
struct LostDeckAlert: ViewModifier {
  // MARK: Internal

  /// The app's objects.
  let root: CompositionRoot

  func body(content: Content) -> some View {
    content
      .task(id: root.lostDeckKey) { await root.checkForLostDeck() }
      .task(id: root.lostDeck.changes) { await root.lostDeck.save() }
      // Draw's scroll hint is for a card with nothing open over it.
      .onChange(of: isShown.wrappedValue, initial: true) { root.draw.noteCovered(isShown.wrappedValue) }
      .alert(Text(LostDeckWords.title), isPresented: isShown, presenting: root.lostDeckShown) { deck in
        Button { root.lostDeck.acknowledge(deck) } label: { Text(LostDeckWords.done) }
      } message: { deck in
        Text(LostDeckWords.message(for: deck))
      }
  }

  // MARK: Private

  /// Whether it shows. The system's `false` as it closes changes nothing:
  /// only the button counts as having read it.
  private var isShown: Binding<Bool> {
    Binding { root.lostDeckShown != nil } set: { _ in
      // The model decides, once the button is tapped.
    }
  }
}
