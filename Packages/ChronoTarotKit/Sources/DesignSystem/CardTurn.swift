import Foundation
import SwiftUI

/// Runs the turn once, when it appears face down.
struct CardTurn: View {
  // MARK: Lifecycle

  init(imageURL: URL?, aspectRatio: Double, isReversed: Bool, startsFaceUp: Bool, art: CardArtLoader) {
    self.imageURL = imageURL
    self.aspectRatio = aspectRatio
    self.isReversed = isReversed
    self.art = art
    _isFaceUp = State(initialValue: startsFaceUp)
  }

  // MARK: Internal

  /// The card's face, always upright: TurningCard turns a reversed card in
  /// its own plane as it turns over, so turning the face too would turn it a
  /// full turn, back upright (re: #149).
  var face: CardFace {
    CardFace(imageURL: imageURL, aspectRatio: aspectRatio, isReversed: false, loader: art)
  }

  var body: some View {
    let style = RevealStyle(reduceMotion: reduceMotion)
    TurningCard(
      angle: isFaceUp ? 0 : Self.faceDown,
      style: style,
      isReversed: isReversed,
      aspectRatio: aspectRatio,
      face: face,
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

  private let imageURL: URL?
  private let aspectRatio: Double
  private let isReversed: Bool

  /// The art, kept by the revealing card so it outlives this turn.
  private let art: CardArtLoader
}
