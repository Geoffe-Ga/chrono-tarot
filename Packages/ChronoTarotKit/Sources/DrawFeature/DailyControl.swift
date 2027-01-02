import TarotCore

/// The card of the day's control, beside the gear at the draw control: the
/// invitation to draw today's card, or today's card once it is drawn
/// (FR-DAY-3, FR-DAY-4).
///
/// It stands level with the clock, so it takes no height from the words and
/// the orb. Its symbol tells a day whose card is drawn from one whose card is
/// not; the word under it is the same for both, and VoiceOver reads the
/// title (docs/SPEC.md 15, #281).
struct DailyControl: Equatable {
  // MARK: Lifecycle

  /// The control for `status`.
  init(status: DailyStatus) {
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

  /// What VoiceOver reads it as: what it does.
  let title: DrawCopy

  /// The SF Symbol on it: the moon's phase once the card is drawn, and
  /// before that one that names no phase.
  let symbolName: String

  /// The name of the phase the symbol draws, which VoiceOver reads as the
  /// control's value, or `nil` before the card is drawn.
  let stamp: DrawCopy?

  // MARK: Private

  private static let unstamped = "moon.stars"
}
