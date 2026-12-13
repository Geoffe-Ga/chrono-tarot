import SwiftUI

/// Card detail's art beside its heading: the art first, then the heading,
/// top-aligned, with the art as wide as ``CardDetailMetrics`` allows for the
/// row's `budget` and the heading's height at each width it tries. The row
/// is as tall as the taller of the two.
///
/// The row keeps no cache. With the development pack's longest headings, on
/// every watch watchOS 26 runs on, the heading fits beside the art at its
/// first width at the default text size. Each call of
/// ``frames(origin:rowWidth:budget:aspectRatio:headingHeight:)`` then
/// measures it twice, and a layout pass, which sizes the row and then
/// places it, about four times (re: #184, measured by `CardDetailPageTests`).
/// A heading too tall for the budget, as at the largest accessibility text
/// sizes, steps the art narrower a point at a time, down to
/// ``CardDetailMetrics/minimumArtWidth``. That costs a measurement for each
/// step, up to about thirty on the widest screen.
struct CardDetailRow: Layout {
  // MARK: Internal

  /// Where the row puts its art and its heading, and the size it takes.
  struct Frames: Equatable {
    let art: CGRect
    let heading: CGRect

    /// As wide as the row was offered, or as the art and the gap beside it
    /// where those are wider, and as tall as the taller of the art and the
    /// heading.
    let size: CGSize
  }

  /// The height the row may take, or `nil` before the page is measured.
  let budget: Double?

  /// The art's width over its height.
  let aspectRatio: Double

  /// The art's and the heading's frames in a row `rowWidth` wide at
  /// `origin`, beside a heading `headingHeight(width)` points tall when
  /// `width` points wide: the art at the row's corner, and the heading
  /// right of it, a medium gap away, in the rest of the row, both from the
  /// row's top.
  ///
  /// Offered a width narrower than the art and the gap beside it, the row
  /// reports that width instead, whatever the offer: SwiftUI's 10-point
  /// stand-in when it asks for the row's ideal size, or any other narrow
  /// width. Once the page is measured the art never narrows below
  /// ``CardDetailMetrics/minimumArtWidth``, so the row is then at least that
  /// and the gap wide. Before then the art takes its fraction of whatever
  /// width the row is offered. Either way the art lies within the row's
  /// frame. A heading given no width may still draw past it, as any view
  /// offered less than it needs does.
  static func frames(
    origin: CGPoint,
    rowWidth: Double,
    budget: Double?,
    aspectRatio: Double,
    headingHeight: (Double) -> Double,
  ) -> Frames {
    let artWidth = CardDetailMetrics.artWidth(
      rowWidth: rowWidth,
      budget: budget,
      aspectRatio: aspectRatio,
      headingHeight: headingHeight,
    )
    let headingWidth = max(0, rowWidth - artWidth - Spacing.medium)
    let art = CGRect(x: origin.x, y: origin.y, width: artWidth, height: artWidth / aspectRatio)
    let heading = CGRect(
      x: art.maxX + Spacing.medium,
      y: origin.y,
      width: headingWidth,
      height: headingHeight(headingWidth),
    )
    let size = CGSize(width: max(rowWidth, heading.maxX - origin.x), height: max(art.height, heading.height))
    return Frames(art: art, heading: heading, size: size)
  }

  func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache _: inout ()) -> CGSize {
    let width = Double(proposal.replacingUnspecifiedDimensions().width)
    return measuredFrames(rowWidth: width, origin: .zero, subviews: subviews).size
  }

  func placeSubviews(in bounds: CGRect, proposal _: ProposedViewSize, subviews: Subviews, cache _: inout ()) {
    guard subviews.count == 2 else {
      return
    }

    let frames = measuredFrames(rowWidth: Double(bounds.width), origin: bounds.origin, subviews: subviews)
    subviews[0].place(at: frames.art.origin, proposal: ProposedViewSize(frames.art.size))
    let headingProposal = ProposedViewSize(width: frames.heading.width, height: nil)
    subviews[1].place(at: frames.heading.origin, proposal: headingProposal)
  }

  // MARK: Private

  /// The frames of the art, `subviews[0]`, and the heading, `subviews[1]`,
  /// measured as it is offered each width, in a row `rowWidth` wide at
  /// `origin`. A row of any other number of views draws nothing.
  private func measuredFrames(rowWidth: Double, origin: CGPoint, subviews: Subviews) -> Frames {
    guard subviews.count == 2 else {
      return Frames(art: .zero, heading: .zero, size: CGSize(width: rowWidth, height: 0))
    }

    let heading = subviews[1]
    return Self.frames(origin: origin, rowWidth: rowWidth, budget: budget, aspectRatio: aspectRatio) { width in
      Double(heading.sizeThatFits(ProposedViewSize(width: CGFloat(width), height: nil)).height)
    }
  }
}
