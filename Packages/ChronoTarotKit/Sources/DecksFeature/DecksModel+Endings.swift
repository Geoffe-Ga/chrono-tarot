/// Which line says how a restore or a purchase ended, and on which screen, so
/// that screen alone scrolls to it (UX-5).
extension DecksModel {
  /// The line the last ending said on the page of the deck `id`, or on the
  /// list for `nil`; `nil` if it was said elsewhere.
  func endingLine(on id: String?) -> SettingsCopy? {
    lastEnding?.deckID == id ? lastEnding?.line : nil
  }

  /// Notes that something the wearer asked for ended, and that the screen
  /// they are on says so with `line`. A deck's page that now offers the deck
  /// says that it is owned instead.
  func noteEnding(_ line: SettingsCopy) {
    var said = line
    if case let .ready(_, offer) = page, offer.isOwned {
      said = .deckOwned
    }
    lastEnding = (openedDeckID, said)
    endings += 1
  }
}
