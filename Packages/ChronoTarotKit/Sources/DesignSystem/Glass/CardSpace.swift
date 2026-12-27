public import SwiftUI

/// The empty space a card will fill, framed exactly as the card is: what the
/// draw stage's outline is drawn around while the orb morphs into it, before
/// the card itself appears and turns over.
public struct CardSpace: View {
  // MARK: Lifecycle

  /// The space of a card at `aspectRatio` (width over height).
  public init(aspectRatio: Double) {
    self.aspectRatio = aspectRatio
  }

  // MARK: Public

  public var body: some View {
    Color.clear
      .cardFrame(aspectRatio: aspectRatio)
      .contentShape(Rectangle())
      .accessibilityHidden(true)
  }

  // MARK: Private

  private let aspectRatio: Double
}
