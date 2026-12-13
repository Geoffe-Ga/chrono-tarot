import SwiftUI

/// Makes art that is gone one element VoiceOver reads as `label`, an image,
/// when there is a label; otherwise the art stays hidden from VoiceOver.
struct UnavailableArtLabel: ViewModifier {
  let label: String?

  func body(content: Content) -> some View {
    if let label {
      content
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: label))
        .accessibilityAddTraits(.isImage)
    } else {
      content
    }
  }
}
