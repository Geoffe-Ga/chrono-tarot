import SwiftUI

/// Draws one part of the orb's ``OrbAttraction`` as time passes, and nothing
/// else on the page with it: each frame redraws `content` alone.
///
/// While the attraction does not play there is no timeline at all, and
/// nothing is drawn. It is decoration: hidden from VoiceOver, and never hit.
struct AttractionTimeline<Content: View>: View {
  // MARK: Internal

  /// Whether the orb's caller wants it to draw the eye.
  let isWanted: Bool

  @ViewBuilder let content: (OrbAttraction) -> Content

  var body: some View {
    if OrbAttraction.plays(
      isWanted: isWanted,
      reduceMotion: reduceMotion,
      isLuminanceReduced: isLuminanceReduced,
      scenePhase: scenePhase,
    ) {
      AttractionRun(content: content)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
  }

  // MARK: Private

  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @Environment(\.isLuminanceReduced) private var isLuminanceReduced
  @Environment(\.scenePhase) private var scenePhase
}
