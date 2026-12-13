public import SwiftUI

/// One detail on a card's heading line (``CardDetailHeading``): its words,
/// and whether VoiceOver reads it, which it does not for a detail the
/// heading's title already says.
public struct CardDetailHeadingDetail {
  // MARK: Lifecycle

  /// A detail reading `text`, spoken by VoiceOver unless `isSpoken` is false.
  public init(_ text: Text, isSpoken: Bool = true) {
    self.text = text
    self.isSpoken = isSpoken
  }

  // MARK: Public

  /// Whether VoiceOver reads it.
  public let isSpoken: Bool

  // MARK: Internal

  /// The detail's words.
  let text: Text
}
