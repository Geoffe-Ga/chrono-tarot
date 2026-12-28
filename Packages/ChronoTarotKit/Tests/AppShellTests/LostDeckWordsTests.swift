import Foundation
import Testing
@testable import AppShell

/// What the lost deck's notice says (IAP-4, NFR-7).
struct LostDeckWordsTests {
  /// `swift test` does not compile the catalog, so this reads the default,
  /// and ``AppShellCopyTests`` checks that the catalog says the same.
  @Test
  func `the message names the deck lost and the deck now in use, in that order`() {
    let lost = LostDeck(id: "a", name: "Premium Test Deck", inUse: "Development Deck")
    #expect(String(localized: LostDeckWords.message(for: lost)) == """
    Premium Test Deck is no longer available. Draw and Reference now use Development Deck. \
    If you bought it, use Restore Purchases in Settings.
    """)
  }

  @Test
  func `the title and the button are the catalog's lines`() {
    #expect(LostDeckWords.title.key == AppShellCopy.lostDeckTitle.rawValue)
    #expect(LostDeckWords.done.key == AppShellCopy.lostDeckDone.rawValue)
    #expect(String(localized: LostDeckWords.title) == "Deck no longer available")
    #expect(String(localized: LostDeckWords.done) == "OK")
  }
}
