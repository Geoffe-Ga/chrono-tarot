import Journal

/// What the Journal says when it cannot list the journal (ARCH-9): that the
/// journal could not be opened and has not been changed, when its store
/// would not open (NFR-9), or that it could not be read, when a store that
/// opened failed a read.
public extension JournalModel {
  /// Whether the last reload failed. The entries already loaded stay shown.
  var loadFailed: Bool {
    loadFailure != nil
  }

  /// Whether the last reload failed because the journal could not be
  /// opened at all. Draw and Reference work on meanwhile, and the store's
  /// file is left as it was.
  var isUnopenable: Bool {
    loadFailure == .unopenable
  }

  /// The line saying the last reload failed, or `nil` when it worked.
  internal var loadFailureCopy: JournalCopy? {
    loadFailure.map { $0 == .unopenable ? .unopenable : .loadFailed }
  }
}
