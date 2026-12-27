/// Where Reference's deck stands (ARCH-9).
public enum ReferenceStatus: Hashable, Sendable {
  /// Not read yet, or being read.
  case loading

  /// Read: the groups, cards and details are there to show.
  case ready

  /// It could not be read. Retry reads it again.
  case failed
}
