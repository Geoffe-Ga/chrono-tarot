public import Foundation
public import SwiftUI

/// A drawn card that turns over from its back to its face as it appears, at
/// full height (FR-DRAW-5, docs/SPEC.md 6.3).
///
/// It turns around its vertical axis on a spring that has settled by the end
/// of ``Motion/reveal``, or cross-fades with Reduce Motion on (UX-2). The
/// model decides when the reveal is over: once `isSettled` is true the face
/// shows at once, so a tap that skips the reveal cuts the turn short (UX-1).
public struct RevealingCard: View {
  // MARK: Lifecycle

  /// The card whose art is in `imageURL`, framed at `aspectRatio` (width
  /// over height). It turns over unless `isSettled`.
  public init(imageURL: URL, aspectRatio: Double, isSettled: Bool) {
    self.imageURL = imageURL
    self.aspectRatio = aspectRatio
    self.isSettled = isSettled
  }

  // MARK: Public

  public var body: some View {
    // A new identity when the reveal settles starts the turn over face up,
    // which ends an animation still running. The art lives here, above that
    // identity, so the settle neither blanks it nor decodes it again.
    CardTurn(imageURL: imageURL, aspectRatio: aspectRatio, startsFaceUp: isSettled, art: art)
      .id(isSettled)
  }

  // MARK: Private

  @State private var art = CardArtLoader()

  private let imageURL: URL
  private let aspectRatio: Double
  private let isSettled: Bool
}
