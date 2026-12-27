import Testing

/// One case of the keyword chips' rows: their widths, the row's width, and
/// the rows they make, by index.
struct ChipRowsCase: CustomTestStringConvertible {
  let widths: [Double]
  let width: Double
  let rows: [[Int]]

  var testDescription: String {
    "\(widths) in \(width)"
  }
}
