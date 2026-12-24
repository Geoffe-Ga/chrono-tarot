public import SwiftUI

/// The moon-phase stamp on a card of the day: the phase's symbol beside its
/// name (FR-DAY-4). Draw and the Journal both show it. It takes the font and
/// colour of the text around it, wraps rather than truncates (A11Y-2), and
/// VoiceOver reads the name alone.
public struct MoonPhaseStamp: View {
  // MARK: Lifecycle

  /// The stamp of the phase the feature's catalog calls `name`, drawn by the
  /// SF Symbol `symbolName`. Unless it `showsName`, where large text leaves
  /// no room, the symbol stands alone and VoiceOver still reads the name.
  public init(name: Text, symbolName: String, showsName: Bool = true) {
    self.name = name
    self.symbolName = symbolName
    self.showsName = showsName
  }

  // MARK: Public

  public var body: some View {
    HStack(spacing: Spacing.small) {
      Image(systemName: symbolName)
      if showsName {
        name.fixedSize(horizontal: false, vertical: true)
      }
    }
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(name)
  }

  // MARK: Private

  private let name: Text
  private let symbolName: String
  private let showsName: Bool
}
