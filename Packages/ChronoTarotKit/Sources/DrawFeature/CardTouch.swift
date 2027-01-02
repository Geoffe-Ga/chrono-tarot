/// How a finger can be on the revealed card's screen.
enum CardTouch: Hashable {
  /// Pressing the card or its info button.
  case press

  /// Dragging, anywhere on the screen the card is on.
  case drag
}
