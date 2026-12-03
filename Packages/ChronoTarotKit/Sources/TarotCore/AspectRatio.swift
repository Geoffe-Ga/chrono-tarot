// MARK: - AspectRatio

/// The proportions of a deck's card art, such as 11 by 19.
public struct AspectRatio: Hashable, Sendable {
  /// The relative width.
  public let width: Int

  /// The relative height.
  public let height: Int
}

extension AspectRatio {
  /// Reads `[width, height]`, two positive integers.
  init(_ values: [Int]) throws(DeckDecodingError) {
    guard values.count == 2, values.allSatisfy({ $0 > 0 }) else {
      throw .invalidAspectRatio
    }

    self.init(width: values[0], height: values[1])
  }
}
