public import CoreGraphics
public import SwiftUI

/// The size a view lays itself out at, found by drawing it off screen, so a
/// layout test can compare what a view draws rather than the values it is
/// built from (re: #146, #152). It runs on the Mac host and on the watch
/// simulator, but on the Mac `ImageRenderer` does not scale text for Dynamic
/// Type: a view measured at `.dynamicTypeSize(.accessibility5)` is drawn at
/// the default size there. A test of the accessibility text sizes is real
/// only on the watch simulator legs. Shapes and colours are drawn alike on
/// both, so `drawnBox(of:width:height:)` holds on the Mac host too.
@MainActor
public enum Rendered {
  // MARK: Public

  /// The size `view` takes when offered `width` by `height` points, `nil`
  /// meaning as much as it ideally wants; `nil` if it draws nothing.
  public static func size(of view: some View, width: Double? = nil, height: Double? = nil) -> CGSize? {
    let renderer = ImageRenderer(content: view)
    renderer.proposedSize = ProposedViewSize(width: width.map { CGFloat($0) }, height: height.map { CGFloat($0) })
    renderer.scale = scale
    guard let image = renderer.cgImage else {
      return nil
    }

    return CGSize(width: Double(image.width) / scale, height: Double(image.height) / scale)
  }

  /// The box, in points within the view's own frame of `width` by `height`,
  /// of the pixels `view` draws; `.zero` if it covers none, and `nil` if it
  /// draws nothing at all. The view is drawn centred on a clear canvas three
  /// times as large each way, so whatever it draws past its frame, such as a
  /// card's near edge in a 3D turn drawn with perspective, is drawn and
  /// counted too, at a negative origin or past `width` and `height`
  /// (re: #192, #195).
  ///
  /// A pixel counts when the view covers an eighth of it or more
  /// (`covered`): a 3D turn turned again in its plane leaves faint streaks,
  /// all but transparent, off its corners, which are not the view.
  ///
  /// The view must draw something, if only faintly. One that draws no
  /// pixel, such as `Color.clear`, may be handed a recycled bitmap of the
  /// same size that `ImageRenderer` never cleared, still holding what
  /// another test drew, so its box is not to be trusted (re: #195). The
  /// pixels are read from `cgImage` all the same: drawing into a cleared
  /// context through `render(rasterizationScale:renderer:)` instead
  /// projects a 3D turn's perspective differently from the screen.
  public static func drawnBox(of view: some View, width: Double, height: Double) -> CGRect? {
    let renderer = ImageRenderer(content: view.frame(width: width * 3, height: height * 3))
    renderer.scale = scale
    guard let image = renderer.cgImage else {
      return nil
    }

    let alphas = alphaChannel(of: image)
    let drawn = box(columns: image.width, rows: image.height) { alphas[$0] >= covered }
    return drawn == .zero ? .zero : drawn.offsetBy(dx: -width, dy: -height)
  }

  /// The box, in points, of the pixels that `first` and `second` draw
  /// differently, each in a frame of `width` by `height`; `.zero` if they
  /// draw the same, and `nil` if either draws nothing. It shows what a change
  /// of state changes on a screen, and that it changes nothing else. Both
  /// must be opaque, as a screen over its backdrop is.
  public static func difference(
    between first: some View,
    and second: some View,
    width: Double,
    height: Double,
  ) -> CGRect? {
    let one = pixels(of: first, width: width, height: height)
    let other = pixels(of: second, width: width, height: height)
    guard !one.isEmpty, one.count == other.count else {
      return nil
    }

    return box(columns: Int(width * scale), rows: Int(height * scale)) { pixel in
      (0 ..< 3).contains { abs(Int(one[pixel * 4 + $0]) - Int(other[pixel * 4 + $0])) >= Int(covered) }
    }
  }

  /// The colour in the middle of `view`, drawn in a frame of `width` by
  /// `height`, as sRGB red, green and blue from 0 to 255; empty if it draws
  /// nothing. The middle must be opaque.
  public static func middleColor(of view: some View, width: Double = 20, height: Double = 20) -> [UInt8] {
    let renderer = ImageRenderer(content: view.frame(width: width, height: height))
    guard let image = renderer.cgImage, let space = CGColorSpace(name: CGColorSpace.sRGB) else {
      return []
    }

    var pixel = [UInt8](repeating: 0, count: 4)
    pixel.withUnsafeMutableBytes { buffer in
      let context = CGContext(
        data: buffer.baseAddress,
        width: 1,
        height: 1,
        bitsPerComponent: 8,
        bytesPerRow: 4,
        space: space,
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue,
      )
      // At its own size, moved so that its middle pixel is the one kept.
      let origin = CGPoint(x: -image.width / 2, y: -image.height / 2)
      context?.draw(image, in: CGRect(origin: origin, size: CGSize(width: image.width, height: image.height)))
    }
    return Array(pixel.prefix(3))
  }

  // MARK: Internal

  /// The least alpha of a pixel `drawnBox(of:width:height:)` counts as the
  /// view's: an eighth covered. The streaks a turned card leaves are at most
  /// 12, so this clears them with room to spare, and a pixel a sloping edge
  /// crosses still counts once it is an eighth inside.
  static let covered: UInt8 = 32

  // MARK: Private

  /// The pixels drawn per point: enough to measure to half a point.
  private static let scale = 2.0

  /// The box, in points, of the pixels that `counts`, of an image of
  /// `columns` by `rows` whose pixels are numbered row by row from the top;
  /// `.zero` if none does.
  private static func box(columns: Int, rows: Int, counts: (Int) -> Bool) -> CGRect {
    var left = columns
    var right = -1
    var top = rows
    var bottom = -1
    for row in 0 ..< rows {
      for column in 0 ..< columns where counts(row * columns + column) {
        (left, right) = (min(left, column), max(right, column))
        (top, bottom) = (min(top, row), max(bottom, row))
      }
    }
    guard right >= left else {
      return .zero
    }

    return CGRect(
      x: Double(left) / scale,
      y: Double(top) / scale,
      width: Double(right - left + 1) / scale,
      height: Double(bottom - top + 1) / scale,
    )
  }

  /// The red, green, blue and alpha of every pixel `view` draws in a frame of
  /// `width` by `height`, row by row from the top; empty if it draws nothing.
  private static func pixels(of view: some View, width: Double, height: Double) -> [UInt8] {
    let renderer = ImageRenderer(content: view.frame(width: width, height: height))
    renderer.scale = scale
    guard let image = renderer.cgImage, let space = CGColorSpace(name: CGColorSpace.sRGB) else {
      return []
    }

    var bytes = [UInt8](repeating: 0, count: image.width * image.height * 4)
    bytes.withUnsafeMutableBytes { buffer in
      let context = CGContext(
        data: buffer.baseAddress,
        width: image.width,
        height: image.height,
        bitsPerComponent: 8,
        bytesPerRow: image.width * 4,
        space: space,
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue,
      )
      context?.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
    }
    return bytes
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
