import SwiftUI

/// A stand-in heading whose height depends only on the width it is offered:
/// `tall` when narrower than `narrowerThan`, `short` otherwise. It lets a
/// row test reason about the art's width without any font.
struct StepHeading: Layout {
  let narrowerThan: Double
  let tall: Double
  let short: Double

  func sizeThatFits(proposal: ProposedViewSize, subviews _: Subviews, cache _: inout ()) -> CGSize {
    let width = Double(proposal.width ?? 0)
    return CGSize(width: width, height: width < narrowerThan ? tall : short)
  }

  func placeSubviews(in bounds: CGRect, proposal _: ProposedViewSize, subviews: Subviews, cache _: inout ()) {
    for subview in subviews {
      subview.place(at: bounds.origin, proposal: .zero)
    }
  }
}
