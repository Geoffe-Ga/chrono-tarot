/// What the root's page reactions run on: a change of either part runs
/// `CompositionRoot.pageChanged()` again (ARCH-8).
///
/// The area part runs it on every change of page, so Draw always knows
/// whether it is on screen, and swiping to Reference loads its deck while
/// swiping away cancels a load still running. The Retry part runs it on each
/// Retry of Reference. Once Reference's deck is read, a load reads nothing.
public struct PageChange: Hashable, Sendable {
  /// The area on screen.
  public let area: Area

  /// How many Retries of Reference's deck have been asked for.
  public let referenceAttempt: Int
}
