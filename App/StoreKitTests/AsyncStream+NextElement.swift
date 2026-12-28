extension AsyncStream where Element: Sendable {
  /// The next element, waited for if there is none yet, or `nil` once the
  /// stream has ended or the task is cancelled. Each element is given once.
  ///
  /// The iterator lives and dies in this call. It is not `Sendable`, so a
  /// closure on the main actor may not hold one and await its `next()`, which
  /// runs elsewhere: Xcode 27.2 refuses to compile that. The stream is
  /// `Sendable`, and keeps what was not yet read for the next call.
  func nextElement() async -> Element? {
    for await element in self {
      return element
    }
    return nil
  }
}
