import SwiftUI

/// Card detail's art beside its heading: the art first, then the heading,
/// top-aligned, with the art as wide as ``CardDetailMetrics`` allows for the
/// row's `budget` and the heading's height at each width it tries. The row
/// is as tall as the taller of the two.
struct CardDetailRow: Layout {
  // MARK: Internal

  /// The height the row may take, or `nil` before the page is measured.
  let budget: Double?

  /// The art's width over its height.
  let aspectRatio: Double

  func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache _: inout ()) -> CGSize {
    let width = Double(proposal.replacingUnspecifiedDimensions().width)
    let (art, heading) = sizes(rowWidth: width, subviews: subviews)
    return CGSize(width: width, height: max(art.height, heading.height))
  }

  func placeSubviews(in bounds: CGRect, proposal _: ProposedViewSize, subviews: Subviews, cache _: inout ()) {
    guard subviews.count == 2 else {
      return
    }

    let (art, heading) = sizes(rowWidth: Double(bounds.width), subviews: subviews)
    subviews[0].place(at: bounds.origin, proposal: ProposedViewSize(art))
    subviews[1].place(
      at: CGPoint(x: bounds.minX + art.width + Spacing.medium, y: bounds.minY),
      proposal: ProposedViewSize(width: heading.width, height: nil),
    )
  }

  // MARK: Private

  /// The art's size, and the heading's beside it, in a row `rowWidth` wide.
  private func sizes(rowWidth: Double, subviews: Subviews) -> (art: CGSize, heading: CGSize) {
    guard subviews.count == 2 else {
      return (.zero, .zero)
    }

    let heading = subviews[1]
    let artWidth = CardDetailMetrics.artWidth(rowWidth: rowWidth, budget: budget, aspectRatio: aspectRatio) { width in
      Double(heading.sizeThatFits(ProposedViewSize(width: CGFloat(width), height: nil)).height)
    }
    let headingWidth = max(0, rowWidth - artWidth - Spacing.medium)
    let headingHeight = heading.sizeThatFits(ProposedViewSize(width: CGFloat(headingWidth), height: nil)).height
    return (
      CGSize(width: artWidth, height: artWidth / aspectRatio),
      CGSize(width: headingWidth, height: headingHeight),
    )
  }
}
