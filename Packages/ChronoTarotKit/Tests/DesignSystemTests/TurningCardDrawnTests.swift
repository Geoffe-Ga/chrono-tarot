import CoreGraphics
import SwiftUI
import Testing
import TestSupport
@testable import DesignSystem

/// What SwiftUI draws, the ground truth for the fit TurningCardTests checks
/// as a pure function: the reveal's 3D turn is drawn with perspective, which
/// makes the card's near edge taller than its frame mid-turn, upright or
/// reversed, unless the fit makes the card that much smaller (re: #192).
@MainActor
struct TurningCardDrawnTests {
  /// The turning card, drawn off screen at the angles where it is largest,
  /// stays within the frame it lies in upright, upright and reversed.
  /// Without the perspective in the fit, a card drawn 110 by 190 points
  /// overflows its frame by 38 points above and below at 80°.
  @Test(arguments: [30.0, 60, 80, 89, 91, 100, 120, 150])
  func `the drawn card stays within its upright frame`(angle: Double) throws {
    for (width, height) in [(110.0, 190.0), (100, 100), (150, 100)] {
      for isReversed in [false, true] {
        let card = TurningCard(
          angle: angle,
          style: .turnOver,
          isReversed: isReversed,
          aspectRatio: width / height,
          face: Palette.warning,
          back: Palette.cardBack,
        )
        .frame(width: width, height: height)
        let drawn = try #require(Rendered.drawnBox(of: card, width: width, height: height))
        let label = "\(angle)° at \(width) by \(height), reversed \(isReversed): drawn \(drawn)"
        // Half a pixel either way at the scale drawn, and a little more, for
        // where a sloping edge crosses a pixel.
        let frame = CGRect(x: 0, y: 0, width: width, height: height).insetBy(dx: -1, dy: -1)
        #expect(frame.contains(drawn), "\(label)")
        #expect(drawn.width >= 1 && drawn.height >= 1, "\(label) draws the card")
      }
    }
  }
}
