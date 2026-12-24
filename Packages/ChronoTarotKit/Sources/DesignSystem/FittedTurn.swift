import Foundation
import SwiftUI

/// Turns a framed card `degrees` in its own plane and makes it as much
/// smaller as it must be to stay within the frame it lies in upright, so a
/// card taller than it is wide never overflows the screen's edges as it
/// passes edge on (re: #158). Upright and reversed it is full size.
///
/// SwiftUI animates `degrees`, so the scale follows the angle frame by frame.
struct FittedTurn: ViewModifier, @MainActor Animatable {
  var degrees: Double
  let aspectRatio: Double

  var animatableData: Double {
    get { degrees }
    set { degrees = newValue }
  }

  func body(content: Content) -> some View {
    content
      .rotationEffect(.degrees(degrees))
      .scaleEffect(Self.scale(degrees: degrees, aspectRatio: aspectRatio))
  }

  /// The scale at which a card `aspectRatio` wide and one tall, showing
  /// `foreshortening` of its width (|cos| of a turn about its vertical
  /// axis, as Draw's reveal turns it over) and turned `degrees` in its own
  /// plane, just fits within its upright frame: the smaller of the frame's
  /// width and height over the turned card's, and never more than full size
  /// (re: #158, #187).
  ///
  /// `perspective` is the one the turn about the vertical axis is drawn
  /// with, as `rotation3DEffect` takes it: it puts the eye the card's longer
  /// side over `perspective` from the card, so the near edge, half the
  /// card's width times the turn's |sin| nearer, is drawn that much farther
  /// from the centre. Its corners lie farthest out however the card then
  /// turns in its plane, so the whole box grows by the near edge's
  /// magnification, and the card is made that much smaller. No perspective,
  /// the default, draws the turn flat, as card detail's flip, which turns
  /// only in the card's plane, needs (re: #192).
  ///
  /// `perspective` is meant to lie in 0 ..< 2. The near edge comes at most
  /// half the longer side nearer, so below 2 the eye is always beyond it and
  /// every card fits at some scale. From 2, a square or wider card turned
  /// edge on has the eye at or within its near edge, which SwiftUI cannot
  /// draw within any frame, so there the scale is 0, never negative.
  nonisolated static func scale(
    degrees: Double,
    aspectRatio: Double,
    foreshortening: Double = 1,
    perspective: Double = 0,
  ) -> Double {
    // The box repeats every half turn, and folding the angle into one makes a
    // card upright or reversed exactly full size, as sin(.pi) is not zero.
    let radians = degrees.truncatingRemainder(dividingBy: 180) * .pi / 180
    let cosine = abs(Foundation.cos(radians))
    let sine = abs(Foundation.sin(radians))
    let shownWidth = aspectRatio * foreshortening
    let turnedWidth = shownWidth * cosine + sine
    let turnedHeight = shownWidth * sine + cosine
    // The near edge is drawn 1/(1 − nearer/eye) as far out, so the card is made
    // (1 − nearer/eye) as large; both in units of the card's height. An eye at
    // or within the near edge leaves nothing that fits.
    let turnSine = (1 - foreshortening * foreshortening).squareRoot()
    let eye = max(aspectRatio, 1)
    let unmagnified = max(0, 1 - perspective * aspectRatio / 2 * turnSine / eye)
    // One of the two is infinite edge on, never both, as sine + cosine ≥ 1.
    return min(1, unmagnified * min(aspectRatio / turnedWidth, 1 / turnedHeight))
  }
}
