@testable import DecksFeature

/// Records what a model would have told a VoiceOver user.
@MainActor
final class RestoreAnnouncements {
  var heard: [RestoreAnnouncement] = []
}
