import CoreGraphics
import Foundation

/// One spark of the draw orb's burst: where it is and how it looks at a
/// moment of it, in radii of the orb from its middle. Every spark has its
/// fixed direction, so every burst is the same (RNG-1).
struct OrbSpark: Equatable {
  // MARK: Internal

  /// The room a burst takes, in diameters of the orb: to its sides, where
  /// nothing is, and hardly above and below it, where the words and the page
  /// indicator are.
  static let width = 1.5
  static let height = 1.12

  /// How many sparks fly in a burst.
  static let count = 12

  /// From the orb's middle, rightwards and down.
  let place: CGPoint

  /// From the spark's middle to its points.
  let radius: Double

  let opacity: Double

  /// The sparks, `progress` of the way through a burst. They leave from
  /// behind the orb, slow as they go, and fade over the second half.
  static func burst(at progress: Double) -> [Self] {
    let flown = 1 - (1 - progress) * (1 - progress)
    return (0 ..< count).map { index in
      // Half a step round, so no spark flies straight up at the words.
      let angle = 2 * Double.pi * (Double(index) + 0.5) / Double(count)
      let size = index.isMultiple(of: 2) ? largeRadius : smallRadius
      let distance = start + flown * (reach(at: angle, radius: size) - start)
      return Self(
        place: CGPoint(x: distance * Foundation.cos(angle), y: distance * Foundation.sin(angle)),
        radius: size,
        opacity: min(1, 2 * (1 - progress)),
      )
    }
  }

  // MARK: Private

  /// How far out a spark starts: behind the orb.
  private static let start = 0.8

  private static let largeRadius = 0.12
  private static let smallRadius = 0.07

  /// The furthest a spark flies.
  private static let furthest = 1.4

  /// How far a spark of `radius` flies at `angle`: until it touches the edge
  /// of the burst's room.
  private static func reach(at angle: Double, radius: Double) -> Double {
    min((width - radius) / abs(Foundation.cos(angle)), (height - radius) / abs(Foundation.sin(angle)), furthest)
  }
}
