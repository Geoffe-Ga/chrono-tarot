/// What the wait for a stuck wearer runs on. The view keys its task on it, so
/// whatever changes it ends the wait, and begins another if there is still one
/// to make (ARCH-8).
struct HintWait: Hashable {
  /// Whether there is a wait to make: a card lies face up in plain sight.
  let isWaiting: Bool

  /// How many times the wait has begun again.
  let restarts: Int
}
