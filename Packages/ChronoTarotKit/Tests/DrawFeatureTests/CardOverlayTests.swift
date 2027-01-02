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
  /// button, so a reversed card's foot is exactly the label's height plus the
  /// button's. Side by side the two share a line, so the foot is exactly the
  /// taller of the two; a card too narrow for that stacks them. Either way
  /// the button keeps its 44 pt target.
  @Test
  func `stacked, the label sits above the info button, which keeps its 44 pt target`() async throws {
    let reversed = try await Self.revealed(reversed: true)
    let upright = try await Self.revealed(reversed: false)
    #expect(reversed.showsReversedLabel && !upright.showsReversedLabel)
    let overlay = CardOverlay(
      reveal: reversed,
      showsNotSaved: false,
      foot: .stacked,
      showInfo: Self.nothing,
      press: Self.nothing,
    )
    let button = try #require(Self.measure(overlay.infoButton))
    #expect(button.width >= Spacing.tapTarget && button.height >= Spacing.tapTarget, "a 44 pt target: \(button)")
    // Compared in Double, the type of the Spacing tokens, never mixed with
    // CGFloat inside an expectation.
    let buttonHeight = Double(button.height)
    for foot in [CardFoot.beside, .stacked] {
      let uprightFoot = try Double(#require(Self.size(of: upright, foot: foot)).height)
      #expect(uprightFoot == Self.footAbove + buttonHeight, "an upright card's foot is the button alone, \(foot)")
    }
    let label = try Double(#require(Self.measure(overlay.reversedLabel)).height)
    let stacked = try Double(#require(Self.size(of: reversed, foot: .stacked)).height)
    let narrow = try Double(#require(Self.size(of: reversed, foot: .beside)).height)
    let beside = try Double(#require(Self.size(of: reversed, foot: .beside, width: 400)).height)
    #expect(stacked == Self.footAbove + label + buttonHeight, "stacked, the label takes a line of its own")
    #expect(narrow == stacked, "a card too narrow for the two side by side stacks them")
    #expect(beside == Self.footAbove + max(label, buttonHeight), "side by side, the two share a line")
  }

  /// "Reversed" is what tells a reversed card without colour (A11Y-4), so it
  /// is a word at any width: beside the info button on the 40 mm watch it had
  /// about 20 pt, and was set one letter to a line (re: #58).
  @Test
  func `the Reversed label is one whole word however narrow the card`() async throws {
    let overlay = try await CardOverlay(
      reveal: Self.revealed(reversed: true),
      showsNotSaved: false,
      foot: .beside,
      showInfo: Self.nothing,
      press: Self.nothing,
    )
    let roomy = try #require(Self.measure(overlay.reversedLabel, width: 400))
    let narrow = try #require(Self.measure(overlay.reversedLabel, width: 20))
    #expect(narrow == roomy, "\(narrow) against \(roomy)")
  }

  /// Offered too little height, as on a 40 mm watch at the largest text
  /// size, the notices keep every line rather than truncate (A11Y-2): the
  /// overlay is as tall squeezed as it wants to be.
  @Test(arguments: [CardFoot.beside, .stacked])
  func `squeezed, the notices keep every line rather than truncate`(foot: CardFoot) async throws {
    let screen = try await Self.revealed(reversed: true)
    let ideal = try #require(Self.size(of: screen, foot: foot, showsNotSaved: true))
    let squeezed = try #require(Self.size(of: screen, foot: foot, showsNotSaved: true, height: 1))
    #expect(ideal.height > Spacing.tapTarget, "the notices take room of their own")
    #expect(squeezed.height >= ideal.height, "a notice truncated: \(squeezed) against \(ideal)")
  }

  /// Where the scroll hint does not fit the card with what else is over it, the
  /// hint gives way whole and the rest keeps every word. With the not-saved
  /// line they ran off the top of the 40 mm screen at the largest text size,
  /// and with "Reversed" the info button hung off the card (re: #58).
  @Test(arguments: [CardFoot.beside, .stacked], [false, true])
  func `the scroll hint gives way where it does not fit with the rest`(foot: CardFoot, reversed: Bool) async throws {
    let hinting = try await Self.revealed(reversed: reversed, showsScrollHint: true)
    #expect(hinting.showsScrollHint)
    let retired = try await Self.revealed(reversed: reversed)
    let both = try #require(Self.size(of: hinting, foot: foot, showsNotSaved: !reversed)).height
    let rest = try #require(Self.size(of: retired, foot: foot, showsNotSaved: !reversed)).height
    #expect(both > rest, "with room for all, all show")
    let tight = try #require(Self.size(of: hinting, foot: foot, showsNotSaved: !reversed, height: Double(both) - 1))
    #expect(tight.height < both, "a point short of all, the hint gave way: \(tight) against \(both)")
    let none = try #require(Self.size(of: hinting, foot: foot, showsNotSaved: !reversed, height: 1)).height
    #expect(abs(none - rest) < 0.5, "the rest alone, whole: \(none) against \(rest)")
  }

  /// With nothing but the info button beside it, the hint shows however short
  /// the card, so a wearer with the largest text still learns to scroll.
  @Test
  func `the scroll hint on an upright, saved card never gives way`() async throws {
    let hinting = try await Self.revealed(reversed: false, showsScrollHint: true)
    let ideal = try #require(Self.size(of: hinting, foot: .stacked)).height
    let squeezed = try #require(Self.size(of: hinting, foot: .stacked, height: 1)).height
    #expect(squeezed >= ideal, "the hint gave way: \(squeezed) against \(ideal)")
  }

  /// A card of the day wears its moon-phase stamp over its art, and an
  /// ordinary card draws none (FR-DAY-4). On a card too narrow for the
  /// phase's name the symbol stands alone, so the stamp is never more than a
  /// line tall and never a broken word.
  @Test
  func `a card of the day draws its stamp over the card, and an ordinary card draws none`() async throws {
    let model = try DrawModels.fixture(settings: InMemorySettingsStore(on: [.quickReveal, .scrollHintRetired]))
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
    let overlay = CardOverlay(
      reveal: daily,
      showsNotSaved: false,
      foot: .beside,
      showInfo: Self.nothing,
      press: Self.nothing,
    )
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
      ["DrawCopy.", "NotSavedLine(", "ScrollHintLabel("].contains { line.contains($0) }
        && !line.contains("DrawCopy.infoButton")
    }
    #expect(notices.count == 4, "the not-saved line, the scroll hint, the stamp and the Reversed label")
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

  /// What the info button does in a layout test: nothing.
  private static func nothing() {
    // A layout test opens nothing.
  }

  /// What a press tells a layout test: nothing.
  private static func nothing(_: Bool) {
    // A layout test is not touched.
  }

  /// The size of one part of the overlay, at the largest text size, offered
  /// `width` and its ideal height.
  private static func measure(_ part: some View, width: Double = width) -> CGSize? {
    Rendered.size(of: part.dynamicTypeSize(.accessibility5), width: width)
  }

  /// The first revealed card the seeded draws turn up `reversed` or upright,
  /// with the scroll hint showing or retired.
  private static func revealed(reversed: Bool, showsScrollHint: Bool = false) async throws -> RevealScreen {
    let model = try DrawModels.fixture(settings: InMemorySettingsStore(on: [.reversals, .quickReveal]))
    for _ in 0 ..< 10 {
      await model.draw()
      if model.revealedCard?.orientation == (reversed ? .reversed : .upright) {
        model.isScrollHintRetired = !showsScrollHint
        model.hint.offer()
        return try #require(RevealScreen(model: model))
      }
      model.returnToDrawControl()
    }
    return try #require(nil as RevealScreen?, "seed 7 should turn up each orientation within ten draws")
  }

  /// The overlay's size over `screen` with `foot`, at the largest text size,
  /// offered `width`, the narrow card's unless given, and `height`, or its
  /// ideal height.
  private static func size(
    of screen: RevealScreen,
    foot: CardFoot,
    showsNotSaved: Bool = false,
    width: Double = width,
    height: Double? = nil,
  ) -> CGSize? {
    let overlay = CardOverlay(
      reveal: screen,
      showsNotSaved: showsNotSaved,
      foot: foot,
      showInfo: Self.nothing,
      press: Self.nothing,
    )
    return Rendered.size(of: overlay.dynamicTypeSize(.accessibility5), width: width, height: height)
  }
}
