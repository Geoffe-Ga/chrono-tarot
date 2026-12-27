/// What the wearer last asked the Draw area for.
enum DrawRequest: Equatable {
  /// An ordinary card, from the orb or Double Tap.
  case card

  /// To draw today's card, from the invitation.
  case drawDaily

  /// To see today's card, from a control that offered no draw. If there turns
  /// out to be none, nothing is drawn (FR-DAY-3).
  case showDaily
}
