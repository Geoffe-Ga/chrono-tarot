import DesignSystem
import Foundation
import Settings
import SwiftUI
import TarotCore
import Testing
import TestSupport
@testable import DrawFeature

/// What sits over the revealed card, measured as drawn rather than built:
/// the foot stacks at the accessibility text sizes and the info button keeps
/// its 44 pt target (#130, A11Y-2), the notices wrap rather than truncate
/// when space runs short, and every notice passes touches through to the
/// card (#121). Re: #146.
@MainActor
struct CardOverlayTests {
  // MARK: Internal

  /// Stacked, the "Reversed" label sits on a line of its own above the info
  /// button, across the card's full width: a reversed card's foot is exactly
  /// the label taller than an upright card's, which is the button alone.
  /// Side by side the two share a line, so it is not. Either way the button
  /// keeps its 44 pt target.
  @Test
  func `stacked, the label sits above the info button, which keeps its 44 pt target`() async throws {
    let reversed = try await Self.revealed(reversed: true)
    let upright = try await Self.revealed(reversed: false)
    #expect(reversed.showsReversedLabel && !upright.showsReversedLabel)
    for foot in [CardFoot.beside, .stacked] {
      let button = try #require(Self.size(of: upright, foot: foot)).height
      #expect(button >= Spacing.tapTarget, "the info button keeps its 44 pt target, \(foot)")
    }
    let overlay = CardOverlay(reveal: reversed, showsNotSaved: false, foot: .stacked) {
      // A layout test opens nothing.
    }
    let label = try #require(Rendered.size(
      of: overlay.reversedLabel.dynamicTypeSize(.accessibility5),
      width: Self.width,
    ))
    let button = try #require(Self.size(of: upright, foot: .stacked)).height
    let stacked = try #require(Self.size(of: reversed, foot: .stacked)).height
    let beside = try #require(Self.size(of: reversed, foot: .beside)).height
    #expect(label.height > 0)
    #expect(stacked == button + label.height, "stacked, the label takes a line of its own above the button")
    #expect(beside != button + label.height, "side by side, the label and the button share a line")
  }

  /// Offered too little height, as on a 40 mm watch at the largest text
  /// size, the notices keep every line rather than truncate (A11Y-2): the
  /// overlay is as tall squeezed as it wants to be.
  @Test(arguments: [CardFoot.beside, .stacked])
  func `squeezed, the notices keep every line rather than truncate`(foot: CardFoot) async throws {
    let screen = try await Self.revealed(reversed: false, showsSwipeHint: true)
    #expect(screen.showsSwipeHint)
    let ideal = try #require(Self.size(of: screen, foot: foot, showsNotSaved: true))
    let squeezed = try #require(Self.size(of: screen, foot: foot, showsNotSaved: true, height: 1))
    #expect(ideal.height > Spacing.tapTarget, "the notices take room of their own")
    #expect(squeezed.height >= ideal.height, "a notice truncated: \(squeezed) against \(ideal)")
  }

  /// Every notice over the card goes through `cardNotice`, which passes taps
  /// and swipes through to the card and lets the notice wrap. ACs 7 and 9 of
  /// #121 rest on that one helper, so a notice written beside it would
  /// break them unseen.
  @Test
  func `every notice over the card goes through cardNotice`() throws {
    let source = try String(contentsOf: Self.overlaySource, encoding: .utf8)
    let code = source.split(separator: "\n").filter { !$0.trimmingCharacters(in: .whitespaces).hasPrefix("//") }
    let notices = code.filter { line in
      (line.contains("DrawCopy.") || line.contains("NotSavedLine(")) && !line.contains("DrawCopy.infoButton")
    }
    #expect(notices.count == 3, "the not-saved line, the swipe hint and the Reversed label")
    for line in notices {
      #expect(line.contains("cardNotice("), "a notice outside cardNotice: \(line)")
    }
    let helperStart = try #require(source.range(of: "private func cardNotice("))
    let helper = source[helperStart.lowerBound...]
    let helperEnd = try #require(helper.range(of: "\n  }\n"))
    let body = helper[..<helperEnd.upperBound]
    #expect(body.contains(".allowsHitTesting(false)"), "a notice passes touches through to the card")
    #expect(body.contains(".fixedSize(horizontal: false, vertical: true)"), "a notice wraps, never truncates")
  }

  // MARK: Private

  /// CardOverlay's source, as written in the repository.
  private static let overlaySource = Repository.root
    .appending(path: "Packages/ChronoTarotKit/Sources/DrawFeature/CardOverlay.swift")

  /// A narrow card: about the width of the reveal on a 40 mm watch, less
  /// the overlay's padding.
  private static let width = 70.0

  /// The first revealed card the seeded draws turn up `reversed` or upright,
  /// with the swipe hint showing or retired.
  private static func revealed(reversed: Bool, showsSwipeHint: Bool = false) async throws -> RevealScreen {
    let model = try DrawModels.fixture(settings: InMemorySettingsStore(on: [.reversals, .quickReveal]))
    for _ in 0 ..< 10 {
      await model.draw()
      if model.revealedCard?.orientation == (reversed ? .reversed : .upright) {
        model.isSwipeHintRetired = !showsSwipeHint
        return try #require(RevealScreen(model: model))
      }
      model.returnToDrawControl()
    }
    return try #require(nil as RevealScreen?, "seed 7 should turn up each orientation within ten draws")
  }

  /// The overlay's size over `screen` with `foot`, at the largest text size,
  /// offered the narrow card's width and `height`, or its ideal height.
  private static func size(
    of screen: RevealScreen,
    foot: CardFoot,
    showsNotSaved: Bool = false,
    height: Double? = nil,
  ) -> CGSize? {
    let overlay = CardOverlay(reveal: screen, showsNotSaved: showsNotSaved, foot: foot) {
      // A layout test opens nothing.
    }
    return Rendered.size(of: overlay.dynamicTypeSize(.accessibility5), width: width, height: height)
  }
}
