import SwiftUI

/// Makes art that is gone one element VoiceOver reads as `label`, an image,
/// when there is a label; otherwise the art stays hidden from VoiceOver.
/// The modifiers are the same either way, so the art keeps its identity,
/// and its decode task, when a failed decode brings the label.
struct UnavailableArtLabel: ViewModifier {
  let label: String?

  func body(content: Content) -> some View {
    content
      .accessibilityElement(children: .ignore)
      .accessibilityLabel(Text(verbatim: label ?? ""))
      .accessibilityAddTraits(.isImage)
      .accessibilityHidden(label == nil)
  }
}
