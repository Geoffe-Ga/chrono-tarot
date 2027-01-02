public import SwiftUI

/// Motion tokens (DS-7): how long things move, and how.
public enum Motion {
  // MARK: Public

  /// How long the drawn card takes to turn over: the owner's 0.8 seconds,
  /// within UX-1's ceiling of 1.2. The model waits this long on the injected
  /// clock, and the animation runs for the same time.
  public static let reveal = Duration.milliseconds(800)

  /// The pace of the turn's spring. A spring with no bounce runs on past its
  /// pace, so it is set shorter than ``reveal``: the card is within half a
  /// degree of face up when the reveal ends, and the settle does not snap.
  public static let turnPace = Duration.milliseconds(600)

  /// How long the draw orb takes to become the card's outline. It runs
  /// before the reveal, outside UX-1's 1.2 second budget for the turn, and
  /// the model waits this long on the injected clock (assumed default on
  /// #28: 0.35 seconds).
  public static let morph = Duration.milliseconds(350)

  /// How long a card in detail takes to flip between upright and reversed
  /// (FR-REF-4, assumed default on #33: 0.4 seconds): a half turn in its own
  /// plane, whose spring runs at ``flipPace`` and has settled when this time
  /// ends, or with Reduce Motion an even cross-fade lasting exactly this
  /// time. It is shorter than ``reveal``, because the wearer asked for it and
  /// is waiting.
  public static let flip = Duration.milliseconds(400)

  /// The pace of the flip's spring. A spring with no bounce runs on past its
  /// pace, so, as ``turnPace`` is for the reveal, it is set shorter than
  /// ``flip``, in the same proportion: the card is within half a degree of
  /// its new way up when ``flip`` ends, as the cross-fade is (re: #158).
  public static let flipPace = Duration.milliseconds(300)

  /// How long a face-up card lies untouched before its wearer seems stuck,
  /// and is shown that scrolling puts it away (owner ruling, 2027-01-02: 8
  /// seconds). The model waits this long on the injected clock.
  public static let stuck = Duration.seconds(8)

  /// How long one bounce of a card that shows it can be scrolled lasts: each
  /// of ``nudgeLifts``, up and down again.
  public static let nudge = nudgeBeat * (2 * nudgeLifts.count)

  /// How slowly the gradient behind the orb drifts: one full cycle of its
  /// mesh (docs/SPEC.md 6.3, assumed default on #28: 20 seconds).
  public static let gradientPeriod = Duration.seconds(20)

  /// The shortest time between two frames of the gradient, in seconds: 30 a
  /// second is smooth for a drift this slow, and spares the battery the
  /// display's full rate (NFR-3).
  public static let gradientFrameInterval = 1.0 / 30

  /// How often a glimmer crosses the draw orb at rest (#281).
  public static let glimmerPeriod = Duration.seconds(4)

  /// How long the orb rests before each glimmer.
  public static let glimmerRest = Duration.seconds(1)

  /// How long a glimmer takes to cross the orb.
  public static let glimmer = Duration.milliseconds(1400)

  /// How often the orb lets off a burst of sparks: as every second glimmer
  /// ends.
  public static let burstPeriod = Duration.seconds(8)

  /// How long a burst lasts.
  public static let burst = Duration.milliseconds(900)

  /// The shortest time between two frames of the glimmer and the burst, in
  /// seconds: the gradient's, so the page is drawn no more often for them
  /// (NFR-3).
  public static let attractionFrameInterval = gradientFrameInterval

  /// How long the orb takes to sink under a finger, and to spring back.
  public static let press = Duration.milliseconds(200)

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

  /// The animation the draw stage runs as it moves into `phase`: the morph's
  /// spring, or an even fade for Reduce Motion (UX-2), into the outline;
  /// nothing elsewhere. The card takes over from the outline at once and
  /// turns over by itself, and the orb returns at once when the card is put
  /// away, as it did before the orb. Nothing moves while the screen is
  /// dimmed in Always On (`isLuminanceReduced`, UX-6), whatever it moves into.
  public static func animation(
    into phase: DrawStagePhase,
    style: MorphStyle,
    isLuminanceReduced: Bool,
  ) -> Animation? {
    guard phase == .outline, !isLuminanceReduced else {
      return nil
    }

    switch style {
    case .morph: return .spring(duration: seconds(morph), bounce: morphBounce)
    case .crossFade: return .easeInOut(duration: seconds(morph))
    }
  }

  /// The animation the draw orb sinks and springs back with, or, for
  /// `reduceMotion`, dims with: it does not move then (``OrbPress``).
  public static func animation(forPress reduceMotion: Bool) -> Animation {
    reduceMotion ? .easeInOut(duration: seconds(press)) : .spring(duration: seconds(press), bounce: pressBounce)
  }

  /// The animation a card in detail flips with in `style`: a spring with no
  /// bounce, paced at ``flipPace``, for the half turn, which has settled by
  /// the time ``flip`` ends, and an even fade lasting ``flip`` for Reduce
  /// Motion (UX-2). Nothing moves while the screen is dimmed in Always On
  /// (`isLuminanceReduced`, UX-6): the card lies the other way at once.
  public static func animation(forFlip style: RevealStyle, isLuminanceReduced: Bool) -> Animation? {
    guard !isLuminanceReduced else {
      return nil
    }

    switch style {
    case .turnOver: return .spring(duration: seconds(flipPace))
    case .crossFade: return .easeInOut(duration: seconds(flip))
    }
  }

  /// The animation a page scrolls with to show a line that came in below the
  /// screen: an even glide, or none for Reduce Motion (UX-2) and while the
  /// screen is dimmed in Always On (UX-6), when the page is there at once.
  public static func animation(forScroll style: RevealStyle, isLuminanceReduced: Bool) -> Animation? {
    style == .crossFade || isLuminanceReduced ? nil : .easeInOut(duration: 0.3)
  }

  // MARK: Internal

  /// How far up each bounce of the card lifts it, in points: a few times,
  /// gently, and a little less each time as it comes to rest.
  static let nudgeLifts: [Double] = [12, 9, 6]

  /// How long the card takes to rise, and as long again to come back down.
  static let nudgeBeat = Duration.milliseconds(350)

  /// The bounce of the morph's spring: a little, so the outline settles
  /// with life but without a wobble.
  static let morphBounce = 0.15

  /// The bounce of the press's spring: enough to feel like a key let go.
  static let pressBounce = 0.35
}
