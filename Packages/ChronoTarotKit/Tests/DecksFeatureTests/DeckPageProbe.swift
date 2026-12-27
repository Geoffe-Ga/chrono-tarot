@testable import DecksFeature

/// The model a ``HookedDeckStore``'s hook asks about, and what it saw.
@MainActor
final class DeckPageProbe {
  var model: DecksModel?
  var offers: [DeckOffer?] = []
}
