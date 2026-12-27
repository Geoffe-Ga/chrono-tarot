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
///
/// Every size is measured at `.accessibility5`, but `ImageRenderer` on the
/// Mac host does not scale text for Dynamic Type, so the largest text size
/// is real only on the watch simulator legs, which run these tests too. On
/// the Mac they check the same layout at the default text size, on a card
/// narrow enough that the words still wrap.
@MainActor
struct CardOverlayTests {
  // MARK: Internal

  /// Stacked, the "Reversed" label sits on a line of its own above the info
  /// button, across the card's full width, so a reversed card's foot is
  /// exactly the label's height plus the button's. Side by side the two
  /// share a line, the label in the width the button leaves, so the foot is
  /// exactly the taller of the two. Either way the button keeps its 44 pt
  /// target.
  @Test
  func `stacked, the label sits above the info button, which keeps its 44 pt target`() async throws {
    let reversed = try await Self.revealed(reversed: true)
    let upright = try await Self.revealed(reversed: false)
    #expect(reversed.showsReversedLabel && !upright.showsReversedLabel)
    let overlay = CardOverlay(reveal: reversed, showsNotSaved: false, foot: .stacked) {
      // A layout test opens nothing.
    }
    let button = try #require(Self.measure(overlay.infoButton))
    #expect(button.width >= Spacing.tapTarget && button.height >= Spacing.tapTarget, "a 44 pt target: \(button)")
    // Compared in Double, the type of the Spacing tokens, never mixed with
    // CGFloat inside an expectation.
    let buttonHeight = Double(button.height)
    for foot in [CardFoot.beside, .stacked] {
      let uprightFoot = try Double(#require(Self.size(of: upright, foot: foot)).height)
      #expect(uprightFoot == Self.footAbove + buttonHeight, "an upright card's foot is the button alone, \(foot)")
    }
    let fullWidth = try Double(#require(Self.measure(overlay.reversedLabel)).height)
    let besideWidth = Self.width - Double(button.width)
    let besideButton = try Double(#require(Self.measure(overlay.reversedLabel, width: besideWidth)).height)
    let stacked = try Double(#require(Self.size(of: reversed, foot: .stacked)).height)
    let beside = try Double(#require(Self.size(of: reversed, foot: .beside)).height)
    #expect(stacked == Self.footAbove + fullWidth + buttonHeight, "stacked, the label takes a line of its own")
    #expect(beside == Self.footAbove + max(besideButton, buttonHeight), "side by side, the two share a line")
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

  /// A card of the day wears its moon-phase stamp over its art, and an
  /// ordinary card draws none (FR-DAY-4). On a card too narrow for the
  /// phase's name the symbol stands alone, so the stamp is never more than a
  /// line tall and never a broken word.
  @Test
  func `a card of the day draws its stamp over the card, and an ordinary card draws none`() async throws {
    let model = try DrawModels.fixture(settings: InMemorySettingsStore(on: [.quickReveal, .swipeHintRetired]))
    await model.refreshCardOfTheDay()
    model.requestCardOfTheDay()
    await model.completeRequestedDraw()
    let daily = try #require(RevealScreen(model: model))
    #expect(daily.stamp != nil)
    let ordinary = try await Self.revealed(reversed: false)
    #expect(ordinary.stamp == nil)
    let footOnly = try #require(Self.size(of: ordinary, foot: .beside))
    let stamped = try #require(Self.size(of: daily, foot: .beside))
    #expect(stamped.height > footOnly.height, "the stamp takes room of its own")
    let overlay = CardOverlay(reveal: daily, showsNotSaved: false, foot: .beside) {
      // A layout test opens nothing.
    }
    let stamp = overlay.stampNotice(Text(verbatim: "Waning Gibbous"), symbolName: "moonphase.waning.gibbous")
      .dynamicTypeSize(.large)
    let named = try #require(Rendered.size(of: stamp.fixedSize(), width: 400)).height
    let narrow = try #require(Rendered.size(of: stamp, width: 40)).height
    #expect(narrow <= named, "the name gave way rather than wrap: \(narrow), \(named)")
  }

  /// Every notice over the card goes through `cardNotice`, which passes taps
  /// and swipes through to the card and lets the notice wrap. ACs 7 and 9 of
  /// #121 rest on that one helper, so a notice written beside it would
  /// break them unseen.
  @Test
  func `every notice over the card goes through cardNotice`() throws {
    let lines = try Repository.sourceLines("Packages/ChronoTarotKit/Sources/DrawFeature/CardOverlay.swift")
    let code = lines.filter { !$0.hasPrefix("//") }
    let notices = code.filter { line in
      (line.contains("DrawCopy.") || line.contains("NotSavedLine(")) && !line.contains("DrawCopy.infoButton")
    }
    #expect(notices.count == 4, "the not-saved line, the swipe hint, the stamp and the Reversed label")
    for line in notices {
      #expect(line.contains("cardNotice("), "a notice outside cardNotice: \(line)")
    }
    let body = try #require(Repository.block(startingWith: "private func cardNotice(", in: lines))
    #expect(body.contains(".allowsHitTesting(false)"), "a notice passes touches through to the card")
    #expect(body.contains(".fixedSize(horizontal: false, vertical: true)"), "a notice wraps, never truncates")
    #expect(
      body.contains(".background(Palette.scrim, in: RoundedRectangle(cornerRadius: Corner.notice))"),
      "a wrapped notice's words stay on its backing, which a capsule would cut into",
    )
  }

  // MARK: Private

  /// A narrow card: about the width of the reveal on a 40 mm watch, less
  /// the overlay's padding.
  private static let width = 70.0

  /// The gap the overlay's stack leaves above its foot, after the spacer,
  /// which takes no height when the overlay is offered its ideal height.
  private static let footAbove = Spacing.small

  /// The size of one part of the overlay, at the largest text size, offered
  /// `width` and its ideal height.
  private static func measure(_ part: some View, width: Double = width) -> CGSize? {
    Rendered.size(of: part.dynamicTypeSize(.accessibility5), width: width)
  }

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
