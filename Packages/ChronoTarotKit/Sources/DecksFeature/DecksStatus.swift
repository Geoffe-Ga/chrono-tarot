/// Where the list of decks stands.
public enum DecksStatus: Equatable, Sendable {
  /// It has not been read yet.
  case loading

  /// It was read, and shows.
  case ready

  /// It could not be read.
  case failed
}
