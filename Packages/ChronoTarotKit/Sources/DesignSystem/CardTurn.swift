import Foundation
import SwiftUI

/// Runs the turn once, when it appears face down.
struct CardTurn: View {
  // MARK: Lifecycle

  init(imageURL: URL, aspectRatio: Double, startsFaceUp: Bool) {
    self.imageURL = imageURL
    self.aspectRatio = aspectRatio
    _isFaceUp = State(initialValue: startsFaceUp)
  }

  // MARK: Internal

  var body: some View {
    let style = RevealStyle(reduceMotion: reduceMotion)
    TurningCard(
      angle: isFaceUp ? 0 : Self.faceDown,
      style: style,
      face: CardFace(imageURL: imageURL, aspectRatio: aspectRatio),
      back: CardBack(aspectRatio: aspectRatio),
    )
    .onAppear {
      withAnimation(Motion.animation(for: style)) { isFaceUp = true }
    }
  }

  // MARK: Private

  /// The angle at which the back faces the wearer.
  private static let faceDown: Double = 180

  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @State private var isFaceUp: Bool

  private let imageURL: URL
  private let aspectRatio: Double
}
