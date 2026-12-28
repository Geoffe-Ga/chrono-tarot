import Foundation

/// What the notice of a lost deck says (IAP-4, docs/adr/0039).
///
/// It does not say why the deck is gone. The app cannot tell a refund from
/// another Apple Account or from a store that lists nothing, and the words
/// hold for each.
enum LostDeckWords {
  /// The notice's title.
  static var title: LocalizedStringResource {
    LocalizedStringResource(
      "lostDeck.title",
      defaultValue: "Deck no longer available",
      bundle: AppShellCopy.bundleDescription,
    )
  }

  /// The button that closes it.
  static var done: LocalizedStringResource {
    LocalizedStringResource("lostDeck.done", defaultValue: "OK", bundle: AppShellCopy.bundleDescription)
  }

  /// What it says of `deck`. Both names come from the packs.
  static func message(for deck: LostDeck) -> LocalizedStringResource {
    LocalizedStringResource(
      "lostDeck.message",
      defaultValue: """
      \(deck.name) is no longer available. Draw and Reference now use \(deck.inUse). \
      If you bought it, use Restore Purchases in Settings.
      """,
      bundle: AppShellCopy.bundleDescription,
    )
  }
}
