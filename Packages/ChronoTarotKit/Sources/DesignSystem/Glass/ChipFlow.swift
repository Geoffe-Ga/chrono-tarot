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

  /// The size chips of `sizes` take in rows of `width`: as wide as the
  /// widest row, and as tall as their rows, each as tall as its tallest
  /// chip, with the gap between rows.
  static func size(of sizes: [CGSize], width: Double, spacing: Double) -> CGSize {
    var widest = 0.0
    var height = 0.0
    for (number, row) in rows(widths: sizes.map { Double($0.width) }, width: width, spacing: spacing).enumerated() {
      var rowWidth = spacing * Double(row.count - 1)
      var rowHeight = 0.0
      for index in row {
        rowWidth += Double(sizes[index].width)
        rowHeight = max(rowHeight, Double(sizes[index].height))
      }
      widest = max(widest, rowWidth)
      height += rowHeight + (number > 0 ? spacing : 0)
    }
    return CGSize(width: widest, height: height)
  }

  func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache _: inout ()) -> CGSize {
    let width = proposal.width ?? .infinity
    return Self.size(of: sizes(of: subviews, in: width), width: width, spacing: spacing)
  }

  func placeSubviews(in bounds: CGRect, proposal _: ProposedViewSize, subviews: Subviews, cache _: inout ()) {
    let sizes = sizes(of: subviews, in: bounds.width)
    var top = Double(bounds.minY)
    for row in Self.rows(widths: sizes.map { Double($0.width) }, width: bounds.width, spacing: spacing) {
      var left = Double(bounds.minX)
      var rowHeight = 0.0
      for index in row {
        subviews[index].place(at: CGPoint(x: left, y: top), proposal: ProposedViewSize(sizes[index]))
        left += Double(sizes[index].width) + spacing
        rowHeight = max(rowHeight, Double(sizes[index].height))
      }
      top += rowHeight + spacing
    }
  }

  // MARK: Private

  /// Each chip's size when offered the row's whole width.
  private func sizes(of subviews: Subviews, in width: Double) -> [CGSize] {
    subviews.map { $0.sizeThatFits(ProposedViewSize(width: width, height: nil)) }
  }
}
