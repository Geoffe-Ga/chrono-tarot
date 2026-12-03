/// The rule of docs/SPEC.md 8.5 about a pack's files: one card image and one
/// thumbnail per position, and no file that nothing names.
///
/// It checks a listing of the pack's files rather than the disk, so it stays
/// pure; the deck library supplies the listing (docs/SPEC.md 9.2).
enum PackFileRules {
  // MARK: Internal

  /// The images every pack holds, as paths relative to the pack's directory.
  static let expected: Set<String> = Set(CardPosition.allCases.flatMap { position in
    ["cards/\(position.rawValue).heic", "thumbs/\(position.rawValue).heic"]
  })

  /// - Parameter files: the pack's regular files, as paths relative to its
  ///   directory, such as `deck.json` and `cards/major.00.heic`.
  static func violations(of files: Set<String>) -> [DeckViolation] {
    let missing = expected.subtracting(files).sorted().map(DeckViolation.missingFile)
    let orphans = files.subtracting(expected).subtracting([manifest]).sorted().map(DeckViolation.orphanFile)
    return missing + orphans
  }

  // MARK: Private

  private static let manifest = "deck.json"
}
