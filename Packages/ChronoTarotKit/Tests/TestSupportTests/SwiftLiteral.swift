/// A string literal in Swift source, and where it stands.
struct SwiftLiteral: Hashable {
  /// Its text, without what it interpolates.
  let text: String

  /// The name of the call whose arguments it is directly among, such as
  /// `Text`, whether alone, in a ternary or in an array; `nil` if none.
  let call: String?

  /// The label of the argument it is in, such as `verbatim`.
  let label: String?

  /// Whether it holds a letter, so there is something to translate.
  var hasWords: Bool {
    text.contains(where: \.isLetter)
  }

  /// Whether it reads as more than one word, as an identifier never does.
  var isPhrase: Bool {
    text.contains(/\p{L}[\p{L}'’]*[,;:.!?…]?\s+\p{L}/)
  }
}
