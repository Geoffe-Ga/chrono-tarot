public import CoreGraphics
public import SwiftUI

/// The size a view lays itself out at, found by drawing it off screen, so a
/// layout test can compare what a view draws rather than the values it is
/// built from (re: #146, #152). It runs on the Mac host and on the watch
/// simulator, but on the Mac `ImageRenderer` does not scale text for Dynamic
/// Type: a view measured at `.dynamicTypeSize(.accessibility5)` is drawn at
/// the default size there. A test of the accessibility text sizes is real
/// only on the watch simulator legs.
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

  // MARK: Private

  /// The pixels drawn per point: enough to measure to half a point.
  private static let scale = 2.0
}
