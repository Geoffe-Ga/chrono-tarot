public import Foundation
public import SwiftUI

/// A drawn card that turns over from its back to its face as it appears, at
/// full height (FR-DRAW-5, docs/SPEC.md 6.3).
///
/// It turns around its vertical axis on a spring that has settled by the end
/// of ``Motion/reveal``, or cross-fades with Reduce Motion on (UX-2). The
/// model decides when the reveal is over: once `isSettled` is true the face
/// shows at once, so a tap that skips the reveal cuts the turn short (UX-1).
///
/// A reversed card turns upside down once its face shows, on the turn's
/// spring; with Reduce Motion on, or when it appears already settled, as it
/// does with quick reveal, it lies reversed without moving.
public struct RevealingCard: View {
  // MARK: Lifecycle

  /// The card whose art is in `imageURL`, framed at `aspectRatio` (width
  /// over height), upside down if `isReversed`. It turns over unless
  /// `isSettled`.
  public init(imageURL: URL, aspectRatio: Double, isReversed: Bool, isSettled: Bool) {
    self.imageURL = imageURL
    self.aspectRatio = aspectRatio
    self.isReversed = isReversed
    self.isSettled = isSettled
  }

  // MARK: Public

  public var body: some View {
    // A new identity when the reveal settles starts the turn over face up,
    // which ends an animation still running. The art lives here, above that
    // identity, so the settle neither blanks it nor decodes it again.
    CardTurn(imageURL: imageURL, aspectRatio: aspectRatio, startsFaceUp: isSettled, art: art)
      .id(isSettled)
      // Scoped to the rotation, so the settle's change of identity is not
      // animated with it.
      .animation(Motion.reversal(for: RevealStyle(reduceMotion: reduceMotion))) { card in
        card.rotationEffect(.degrees(Self.rotation(isReversed: isReversed, isSettled: isSettled)))
      }
  }

  // MARK: Internal

  /// How far the card is turned in its own plane, in degrees: upside down
  /// once a reversed card's face shows, and level otherwise.
  nonisolated static func rotation(isReversed: Bool, isSettled: Bool) -> Double {
    isReversed && isSettled ? 180 : 0
  }

  // MARK: Private

  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @State private var art = CardArtLoader()

  private let imageURL: URL
  private let aspectRatio: Double
  private let isReversed: Bool
  private let isSettled: Bool
}
