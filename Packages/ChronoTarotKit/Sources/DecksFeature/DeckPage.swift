public import DeckLibrary

/// What the page of a deck the wearer opened shows.
public enum DeckPage: Hashable, Sendable {
  /// The deck is being read.
  case loading

  /// The deck could not be read.
  case failed

  /// Its name, preview cards and description, and what is offered.
  case ready(DeckPreview, DeckOffer)
}
