/// The page the view's page task loads (FR-JRN-2, ARCH-12).
public extension JournalModel {
  /// Loads the page requested, if it is still the next one to load.
  func loadRequestedPage() async {
    guard pageRequest == entries.count else {
      return
    }

    await loadMore()
  }
}
