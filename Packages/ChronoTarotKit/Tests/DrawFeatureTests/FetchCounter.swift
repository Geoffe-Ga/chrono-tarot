/// Counts how often a model fetches its deck.
actor FetchCounter {
  /// The fetches so far.
  private(set) var count = 0

  /// Counts one fetch.
  func increment() {
    count += 1
  }
}
