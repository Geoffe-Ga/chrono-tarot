/// Why the journal could not be read or written (ARCH-9).
public enum JournalError: Error, Equatable {
  /// The store could not be reached: it could not be opened, or a read or
  /// write to it failed.
  case unavailable

  /// The store holds an entry this version cannot read: it names a card,
  /// an orientation or a kind that this version does not know. The entry is
  /// left as it is (NFR-9).
  case unreadable
}
