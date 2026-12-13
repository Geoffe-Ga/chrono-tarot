import CoreGraphics
import SwiftUI
import Testing
@testable import DesignSystem

/// What SwiftUI draws, the ground truth for the fit TurningCardTests checks
/// as a pure function: the reveal's 3D turn is drawn with perspective, which
/// makes the card's near edge taller than its frame mid-turn, upright or
/// reversed, unless the fit makes the card that much smaller (re: #192).
@MainActor
struct TurningCardDrawnTests {
  // MARK: Internal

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
        let drawn = try #require(Self.drawnBox(of: card, width: width, height: height))
        let label = "\(angle)° at \(width) by \(height), reversed \(isReversed): drawn \(drawn)"
        // Half a pixel either way at the scale drawn, and a little more, for
        // where a sloping edge crosses a pixel.
        let frame = CGRect(x: 0, y: 0, width: width, height: height).insetBy(dx: -1, dy: -1)
        #expect(frame.contains(drawn), "\(label)")
        #expect(drawn.width >= 1 && drawn.height >= 1, "\(label) draws the card")
      }
    }
  }

  // MARK: Private

  /// The pixels drawn per point.
  private static let scale = 2.0

  /// The least alpha of a pixel counted as the card's: an eighth covered.
  /// The streaks are at most 12, so this clears them with room to spare.
  private static let covered: UInt8 = 32

  /// The box, in points within the card's upright frame, of the pixels a
  /// card `width` by `height` draws, centred on a clear canvas three times
  /// as large each way, so whatever it draws past its frame is drawn too.
  /// A pixel counts when the card covers an eighth of it or more: a 3D turn
  /// turned again in its plane leaves faint streaks, all but transparent,
  /// off its corners, which are not the card.
  private static func drawnBox(of card: some View, width: Double, height: Double) -> CGRect? {
    let renderer = ImageRenderer(content: card.frame(width: width * 3, height: height * 3))
    renderer.scale = scale
    guard let image = renderer.cgImage else {
      return nil
    }

    let alphas = alphaChannel(of: image)
    let columns = image.width
    let rows = image.height
    var left = columns
    var right = -1
    var top = rows
    var bottom = -1
    for row in 0 ..< rows {
      for column in 0 ..< columns where alphas[row * columns + column] >= covered {
        (left, right) = (min(left, column), max(right, column))
        (top, bottom) = (min(top, row), max(bottom, row))
      }
    }
    guard right >= left else {
      return .zero
    }

    return CGRect(
      x: Double(left) / scale - width,
      y: Double(top) / scale - height,
      width: Double(right - left + 1) / scale,
      height: Double(bottom - top + 1) / scale,
    )
  }

  /// The alpha of every pixel of `image`, row by row from the top.
  private static func alphaChannel(of image: CGImage) -> [UInt8] {
    let columns = image.width
    let rows = image.height
    var alphas = [UInt8](repeating: 0, count: columns * rows)
    alphas.withUnsafeMutableBytes { buffer in
      let context = CGContext(
        data: buffer.baseAddress,
        width: columns,
        height: rows,
        bitsPerComponent: 8,
        bytesPerRow: columns,
        space: CGColorSpaceCreateDeviceGray(),
        bitmapInfo: CGImageAlphaInfo.alphaOnly.rawValue,
      )
      context?.draw(image, in: CGRect(x: 0, y: 0, width: columns, height: rows))
    }
    return alphas
  }
}
