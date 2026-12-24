import SwiftUI

/// Lays keyword chips out in rows, left to right, starting a row when the
/// next chip will not fit, so a set of chips takes as many rows as it needs
/// and none is cut off (A11Y-2). Each chip is offered the whole row's width,
/// so a chip wider than the row wraps its own words rather than truncating.
struct ChipFlow: Layout {
  // MARK: Internal

  /// The gap between chips, across a row and between rows.
  let spacing: Double

  /// The chips' rows, by index: each row takes chips in order while their
  /// widths and the gaps between them fit in `width`. A chip wider than
  /// `width` sits on a row of its own.
  static func rows(widths: [Double], width: Double, spacing: Double) -> [[Int]] {
    var rows: [[Int]] = []
    var used = 0.0
    for (index, chip) in widths.enumerated() {
      if let last = rows.indices.last, used + spacing + chip <= width {
        rows[last].append(index)
        used += spacing + chip
      } else {
        rows.append([index])
        used = chip
      }
    }
    return rows
  }

  /// Each chip's frame, by index, when chips of `sizes` flow in rows of
  /// `width` from `origin`: a row's first chip at the row's left, each other
  /// chip a gap after the last, every chip from its row's top, and each row
  /// below the last by the last's tallest chip and the gap. A chip keeps its
  /// own size, so one wider than `width` reaches past the row's right.
  static func frames(of sizes: [CGSize], origin: CGPoint, width: Double, spacing: Double) -> [CGRect] {
    var frames = [CGRect](repeating: .zero, count: sizes.count)
    var top = Double(origin.y)
    for row in rows(widths: sizes.map { Double($0.width) }, width: width, spacing: spacing) {
      var left = Double(origin.x)
      var rowHeight = 0.0
      for index in row {
        frames[index] = CGRect(origin: CGPoint(x: left, y: top), size: sizes[index])
        left += Double(sizes[index].width) + spacing
        rowHeight = max(rowHeight, Double(sizes[index].height))
      }
      top += rowHeight + spacing
    }
    return frames
  }

  /// The size chips of `sizes` take in rows of `width`: as wide as the
  /// widest row, and as tall as their rows, each as tall as its tallest
  /// chip, with the gap between rows. It is the reach of their
  /// ``frames(of:origin:width:spacing:)``, so every chip lies inside it.
  static func size(of sizes: [CGSize], width: Double, spacing: Double) -> CGSize {
    let frames = frames(of: sizes, origin: .zero, width: width, spacing: spacing)
    return CGSize(width: frames.map(\.maxX).max() ?? 0, height: frames.map(\.maxY).max() ?? 0)
  }

  func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache _: inout ()) -> CGSize {
    let width = proposal.width ?? .infinity
    return Self.size(of: sizes(of: subviews, in: width), width: width, spacing: spacing)
  }

  func placeSubviews(in bounds: CGRect, proposal _: ProposedViewSize, subviews: Subviews, cache _: inout ()) {
    let sizes = sizes(of: subviews, in: bounds.width)
    let frames = Self.frames(of: sizes, origin: bounds.origin, width: bounds.width, spacing: spacing)
    for (index, frame) in frames.enumerated() {
      subviews[index].place(at: frame.origin, proposal: ProposedViewSize(frame.size))
    }
  }

  // MARK: Private

  /// Each chip's size when offered the row's whole width.
  private func sizes(of subviews: Subviews, in width: Double) -> [CGSize] {
    subviews.map { $0.sizeThatFits(ProposedViewSize(width: width, height: nil)) }
  }
}
