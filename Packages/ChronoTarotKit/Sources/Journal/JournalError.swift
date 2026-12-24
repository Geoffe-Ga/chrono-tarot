/// Why the journal could not be read or written (ARCH-9).
public enum JournalError: Error, Equatable {
  /// The store could not be opened, so nothing in it can be read or
  /// written this launch. Its file is left exactly as it was: never
  /// deleted, reset or rewritten (NFR-9).
  case unopenable

  /// A read or write to a store that opened failed.
  case unavailable

  /// An entry with the same id is already saved. Nothing was written, and
  /// the entry already saved is unchanged.
  case duplicate

  /// The store holds an entry this version cannot read: it names a card,
  /// an orientation or a kind that this version does not know. The entry is
  /// left as it is (NFR-9).
  case unreadable

  /// The journal does not hold the entry named, so nothing was written: it
  /// was deleted, perhaps while its note was being edited (FR-JRN-4).
  case missing
}
