import Foundation
import Journal
import SwiftUI
import TarotCore
import Testing
import TestSupport
@testable import JournalFeature

/// A Journal row shows which way up the card was drawn (owner ruling 3 on
/// #29, FR-JRN-1): a reversed entry carries a "Reversed" label under its
/// name, and VoiceOver reads the name and then the orientation (A11Y-1). The
/// label is a word, never colour alone (A11Y-4).
@MainActor
struct JournalRowTests {
  // MARK: Internal

  @Test
  func `a reversed entry shows the Reversed label and an upright entry shows none`() {
    #expect(JournalRow(entry: Self.entry(.reversed)).showsReversedLabel)
    #expect(!JournalRow(entry: Self.entry(.upright)).showsReversedLabel)
  }

  @Test
  func `each orientation has its own line`() {
    #expect(JournalRow.copy(for: .upright) == .upright)
    #expect(JournalRow.copy(for: .reversed) == .reversed)
    #expect(JournalRow(entry: Self.entry(.reversed)).orientationCopy == .reversed)
    #expect(JournalRow(entry: Self.entry(.upright)).orientationCopy == .upright)
  }

  @Test
  func `a reversed entry reads to VoiceOver as its name, then reversed`() {
    let row = JournalRow(entry: Self.entry(.reversed))
    // The catalog's English format, given explicitly: the host's bundle
    // holds the catalog uncompiled, where the format would be its key.
    #expect(row.accessibilityLabel(format: "%1$@, %2$@") == "The Fool, \(JournalCopy.reversed.string)")
    #expect(row.accessibilityLabel == row.accessibilityLabel(format: JournalCopy.entryLabel.string))
  }

  @Test
  func `an upright entry reads to VoiceOver as its name, then upright`() {
    let row = JournalRow(entry: Self.entry(.upright))
    #expect(row.accessibilityLabel(format: "%1$@, %2$@") == "The Fool, \(JournalCopy.upright.string)")
  }

  @Test
  func `a row lays out either way up`() {
    _ = JournalRow(entry: Self.entry(.reversed)).body
    _ = JournalRow(entry: Self.entry(.upright)).body
  }

  // MARK: Private

  /// The Fool, drawn lying `orientation`.
  private static func entry(_ orientation: Orientation) -> JournalEntry {
    JournalEntry(
      id: SequentialIDs.id(1),
      position: CardPosition.allCases[0],
      orientation: orientation,
      cardTitle: "The Fool",
      drawnAt: Date(timeIntervalSince1970: 0),
    )
  }
}
