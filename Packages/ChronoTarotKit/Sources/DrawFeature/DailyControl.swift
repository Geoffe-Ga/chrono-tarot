import TarotCore

/// The card of the day's control, beside the gear at the draw control: the
/// invitation to draw today's card, or today's card once it is drawn
/// (FR-DAY-3, FR-DAY-4).
///
/// It stands in the gear's row, in the width the gear leaves free, so it
/// takes no height from the words and the orb and changes none of the
/// stage's layouts (docs/SPEC.md 15, #175).
struct DailyControl: Equatable {
  // MARK: Lifecycle

  /// The control for `status`, which can be seen and touched while it
  /// `isOffered`.
  init(status: DailyStatus, isOffered: Bool) {
    self.isOffered = isOffered
    switch status {
    case .unknown:
      self.title = .dailyUnknown
      self.symbolName = Self.unstamped
      self.stamp = nil

    case .invitation:
      self.title = .dailyInvitation
      self.symbolName = Self.unstamped
      self.stamp = nil

    case let .drawn(phase):
      self.title = .dailyDrawn
      self.symbolName = phase.symbolName
      self.stamp = DrawCopy.moonPhase(phase)
    }
  }

  // MARK: Internal

  /// The words on it.
  let title: DrawCopy

  /// The SF Symbol beside them: the moon's phase once the card is drawn, and
  /// before that one that names no phase.
  let symbolName: String

  /// The name of the phase the symbol draws, which VoiceOver reads as the
  /// control's value, or `nil` before the card is drawn.
  let stamp: DrawCopy?

  /// Whether it can be seen, touched and found by VoiceOver. While a draw
  /// runs it only keeps its place, as the gear does.
  let isOffered: Bool

  // MARK: Private

  private static let unstamped = "moon.stars"
}
