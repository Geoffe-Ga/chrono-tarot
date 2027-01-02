import SwiftUI

/// One run of the attraction, from its first frame until it stops playing and
/// this view goes: the next run is a new view, and begins again from rest.
struct AttractionRun<Content: View>: View {
  // MARK: Internal

  let content: (OrbAttraction) -> Content

  var body: some View {
    TimelineView(.animation(minimumInterval: Motion.attractionFrameInterval)) { context in
      let time = context.date.timeIntervalSinceReferenceDate
      content(OrbAttraction(at: time - (began ?? time)))
        .onChange(of: time, initial: true) {
          if began == nil {
            began = time
          }
        }
    }
  }

  // MARK: Private

  /// The time of the run's first frame.
  @State private var began: Double?
}
