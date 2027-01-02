/// Where the hint that scrolling puts a card away stands: whether it is
/// offered, and the quiet it waits for. ``DrawModel`` decides when that quiet
/// counts (owner feedback, 2027-01-02).
struct ScrollHint: Equatable {
  // MARK: Internal

  /// How many times the quiet has begun again. The task that waits it out is
  /// keyed on it, through ``DrawModel/hintWait``.
  private(set) var restarts = 0

  /// Whether the hint is on the card.
  private(set) var isOffered = false

  /// How many times the card has been asked to bounce. It only ever rises, so
  /// each rise is one bounce for the view to play.
  private(set) var nudges = 0

  /// Whether the app is at the front, as the card's view last reported
  /// through ``DrawModel/noteActive(_:)``.
  var isAppActive = true

  /// Whether something of AppShell's is open over Draw, as it last reported
  /// through ``DrawModel/noteCovered(_:)``.
  var isCovered = false

  /// Whether a finger is down.
  var isTouched: Bool {
    !touches.isEmpty
  }

  /// Takes the hint away at once and begins the quiet again.
  mutating func restart() {
    isOffered = false
    restarts += 1
  }

  /// A finger going down in `touch`, or coming off.
  mutating func note(_ touch: CardTouch, isDown: Bool) {
    if isDown {
      touches.insert(touch)
    } else {
      touches.remove(touch)
    }
    restart()
  }

  /// A new card is on show, which no finger has touched. A card that left
  /// under a finger never said that the finger came off.
  mutating func noteNewCard() {
    touches = []
    restart()
  }

  /// Offers the hint, or has it bounce once more.
  mutating func offer() {
    isOffered = true
    nudges += 1
  }

  // MARK: Private

  private var touches: Set<CardTouch> = []
}
