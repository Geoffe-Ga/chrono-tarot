import SwiftUI

/// A small burst of sparks from behind the draw orb, `progress` of the way
/// through, and nothing while that is `nil` (``OrbAttraction``).
struct OrbSparks: View {
  // MARK: Internal

  /// The orb's diameter.
  let diameter: Double

  let progress: Double?

  var body: some View {
    Canvas { context, size in
      guard let progress else {
        return
      }

      let radius = diameter / 2
      for spark in OrbSpark.burst(at: progress) {
        let middle = CGPoint(
          x: size.width / 2 + spark.place.x * radius,
          y: size.height / 2 + spark.place.y * radius,
        )
        context.fill(
          Self.star(at: middle, radius: spark.radius * radius),
          with: .color(Palette.orbLight.opacity(spark.opacity)),
        )
      }
    }
    // A canvas draws nothing outside its frame, so no spark can reach the
    // clock, the words or the page indicator.
    .frame(width: diameter * OrbSpark.width, height: diameter * OrbSpark.height)
  }

  // MARK: Private

  /// A star with four points and hollow sides, as the sparkle symbol's.
  private static func star(at middle: CGPoint, radius: Double) -> Path {
    Path { path in
      path.move(to: CGPoint(x: middle.x, y: middle.y - radius))
      for tip in [(1.0, 0.0), (0.0, 1.0), (-1.0, 0.0), (0.0, -1.0)] {
        path.addQuadCurve(
          to: CGPoint(x: middle.x + tip.0 * radius, y: middle.y + tip.1 * radius),
          control: middle,
        )
      }
    }
  }
}

#Preview("A burst, halfway") {
  OrbSparks(diameter: 90, progress: 0.4)
}
