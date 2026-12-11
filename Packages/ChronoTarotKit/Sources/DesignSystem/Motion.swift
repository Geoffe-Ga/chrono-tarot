public import SwiftUI

/// Motion tokens (DS-7): how long things move, and how.
public enum Motion {
  /// How long the drawn card takes to turn over: the owner's 0.8 seconds,
  /// within UX-1's ceiling of 1.2. The model waits this long on the injected
  /// clock, and the animation runs for the same time.
  public static let reveal = Duration.milliseconds(800)

  /// The pace of the turn's spring. A spring with no bounce runs on past its
  /// pace, so it is set shorter than ``reveal``: the card is within half a
  /// degree of face up when the reveal ends, and the settle does not snap.
  public static let turnPace = Duration.milliseconds(600)

  /// `duration` in seconds, as SwiftUI's animations take it.
  public static func seconds(_ duration: Duration) -> Double {
    let (seconds, attoseconds) = duration.components
    return Double(seconds) + Double(attoseconds) / 1e18
  }

  /// The animation the reveal runs in `style`: a spring for the turn, which
  /// has settled by the time ``reveal`` ends, and an even fade lasting
  /// ``reveal`` for Reduce Motion (UX-2).
  public static func animation(for style: RevealStyle) -> Animation {
    switch style {
    case .turnOver: .spring(duration: seconds(turnPace))
    case .crossFade: .easeInOut(duration: seconds(reveal))
    }
  }

  /// How a reversed card turns upside down once its face shows: on the
  /// turn's spring, or, with Reduce Motion on, not at all, so it simply lies
  /// reversed (UX-2).
  public static func reversal(for style: RevealStyle) -> Animation? {
    switch style {
    case .turnOver: animation(for: .turnOver)
    case .crossFade: nil
    }
  }
}
