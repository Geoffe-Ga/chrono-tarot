/// Why the journal could not be read or written (ARCH-9).
public enum JournalError: Error, Equatable {
  /// The store could not be reached.
  case unavailable
}
