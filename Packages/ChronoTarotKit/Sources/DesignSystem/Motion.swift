public import SwiftUI

/// Motion tokens (DS-7): how long things move, and how.
public enum Motion {
  /// How long the drawn card takes to turn over: the owner's 0.8 seconds,
  /// within UX-1's ceiling of 1.2. The model waits this long on the injected
  /// clock, and the animation runs for the same time.
  public static let reveal = Duration.milliseconds(800)

  /// `duration` in seconds, as SwiftUI's animations take it.
  public static func seconds(_ duration: Duration) -> Double {
    let (seconds, attoseconds) = duration.components
    return Double(seconds) + Double(attoseconds) / 1e18
  }

  /// The animation the reveal runs in `style`: a spring for the turn, and an
  /// even fade for Reduce Motion (UX-2). Both last ``reveal``.
  public static func animation(for style: RevealStyle) -> Animation {
    switch style {
    case .turnOver: .spring(duration: seconds(reveal))
    case .crossFade: .easeInOut(duration: seconds(reveal))
    }
  }
}
