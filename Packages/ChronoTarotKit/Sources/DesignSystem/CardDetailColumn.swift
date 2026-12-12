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
  let heading: Heading
  let content: Content

  var body: some View {
    VStack(alignment: .leading, spacing: Spacing.medium) {
      CardDetailRow(budget: budget, aspectRatio: aspectRatio) {
        face.modifier(BackgroundExtension())
        heading
      }
      content
    }
    .padding(Spacing.small)
  }

  // MARK: Private

  @ScaledMetric(relativeTo: .body)
  private var firstLine = CardDetailMetrics.firstMeaningLine

  /// The height the art and heading may take, once the page is measured.
  private var budget: Double? {
    visibleHeight.map { height in
      CardDetailMetrics.rowBudget(visibleHeight: height, firstLine: firstLine)
    }
  }
}
