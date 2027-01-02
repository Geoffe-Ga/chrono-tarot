import SwiftUI

/// A band of light crossing the draw orb, `progress` of the way, and nothing
/// while that is `nil` (``OrbAttraction``).
struct OrbGlimmer: View {
  // MARK: Internal

  let progress: Double?

  var body: some View {
    Canvas { context, size in
      guard let progress else {
        return
      }

      let band = Self.band(at: progress)
      let light = Palette.orbLight
      context.fill(Path(ellipseIn: CGRect(origin: .zero, size: size)), with: .linearGradient(
        Gradient(colors: [light.opacity(.zero), light.opacity(Self.brightness), light.opacity(.zero)]),
        startPoint: CGPoint(x: band.start.x * size.width, y: band.start.y * size.height),
        endPoint: CGPoint(x: band.end.x * size.width, y: band.end.y * size.height),
      ))
    }
  }

  /// The edges of the band, either side of its middle, in the unit square of
  /// the orb. It leans, as light on a dome does, and starts and ends wholly
  /// off the orb, so it never appears or vanishes on it.
  static func band(at progress: Double) -> (start: UnitPoint, end: UnitPoint) {
    let middle = (2 * progress - 1) * (0.5 + halfWidth)
    func point(_ distance: Double) -> UnitPoint {
      UnitPoint(x: 0.5 + distance * lean.x, y: 0.5 + distance * lean.y)
    }
    return (point(middle - halfWidth), point(middle + halfWidth))
  }

  // MARK: Private

  /// How bright the middle of the band is.
  private static let brightness = 0.6

  /// Half the band's width, as a share of the orb's diameter.
  private static let halfWidth = 0.22

  /// The direction the band travels in, a unit vector: right and a little
  /// down.
  private static let lean = UnitPoint(x: 0.94, y: 0.34)
}
