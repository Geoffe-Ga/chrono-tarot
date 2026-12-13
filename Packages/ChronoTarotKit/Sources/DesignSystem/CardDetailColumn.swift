import SwiftUI

/// What card detail's page scrolls: the art beside the heading, in a row
/// whose height budget comes from the page's `visibleHeight`, then the
/// content. It takes the height as measured, so it lays out the same drawn
/// off screen, where no geometry change is reported.
struct CardDetailColumn<Heading: View, Content: View>: View {
  // MARK: Internal

  let face: FlippableCardFace
  let aspectRatio: Double

  /// The page's height within its safe area, or `nil` before it is measured.
  let visibleHeight: Double?

  /// The height kept below the row for the first meaning's heading and
  /// first line, scaled by the page to the wearer's text size.
  let firstLine: Double
  let heading: Heading
  let content: Content

  var body: some View {
    VStack(alignment: .leading, spacing: Spacing.medium) {
      CardDetailRow(budget: budget, aspectRatio: aspectRatio) {
        face.modifier(BackgroundExtension())
        // The row lays out two views, the art and the heading, so the
        // heading is one view whatever it holds: several views, or none.
        VStack(alignment: .leading, spacing: 0) { heading }
      }
      content
    }
    .padding(Spacing.small)
  }

  // MARK: Private

  /// The height the art and heading may take, once the page is measured.
  private var budget: Double? {
    visibleHeight.map { height in
      CardDetailMetrics.rowBudget(visibleHeight: height, firstLine: firstLine)
    }
  }
}
