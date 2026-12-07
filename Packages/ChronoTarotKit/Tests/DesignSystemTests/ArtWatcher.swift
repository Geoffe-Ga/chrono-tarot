@testable import DesignSystem

/// Notes whether a loader had art on show each time it started a decode, so a
/// test can prove a new decode never blanks the art already there.
@MainActor
final class ArtWatcher {
  /// The loader watched.
  weak var loader: CardArtLoader?

  /// For each decode, in order, whether art was on show when it started.
  private(set) var shownDuringDecodes: [Bool] = []

  /// Notes whether the loader has art on show now.
  func noteArtOnShow() {
    shownDuringDecodes.append(loader?.isDecoded ?? false)
  }
}
