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

  /// The scale at which a card `aspectRatio` wide and one tall, turned
  /// `degrees` in its own plane, just fits within its upright frame: the
  /// smaller of the frame's width and height over the turned card's.
  nonisolated static func scale(degrees: Double, aspectRatio: Double) -> Double {
    let radians = degrees * .pi / 180
    let cosine = abs(Foundation.cos(radians))
    let sine = abs(Foundation.sin(radians))
    let turnedWidth = aspectRatio * cosine + sine
    let turnedHeight = aspectRatio * sine + cosine
    return min(aspectRatio / turnedWidth, 1 / turnedHeight)
  }
}
