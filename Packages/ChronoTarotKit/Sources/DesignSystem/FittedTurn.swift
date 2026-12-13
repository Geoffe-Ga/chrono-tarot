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
  nonisolated static func scale(degrees: Double, aspectRatio: Double, foreshortening: Double = 1) -> Double {
    // The box repeats every half turn, and folding the angle into one makes a
    // card upright or reversed exactly full size, as sin(.pi) is not zero.
    let radians = degrees.truncatingRemainder(dividingBy: 180) * .pi / 180
    let cosine = abs(Foundation.cos(radians))
    let sine = abs(Foundation.sin(radians))
    let shownWidth = aspectRatio * foreshortening
    let turnedWidth = shownWidth * cosine + sine
    let turnedHeight = shownWidth * sine + cosine
    return min(1, aspectRatio / turnedWidth, 1 / turnedHeight)
  }
}
