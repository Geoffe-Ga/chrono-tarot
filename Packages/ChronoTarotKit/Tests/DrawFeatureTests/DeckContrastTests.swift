import SwiftUI
import Testing
import TestSupport
@testable import DesignSystem
@testable import DrawFeature
@testable import TarotCore

/// The fixed colours laid on a deck's colours read on the lightest backdrop
/// any deck can have (A11Y-3, docs/adr/0040). It is tested here because
/// DesignSystem holds the colours and cannot see TarotCore, which holds the
/// limit and the formula.
@MainActor
struct DeckContrastTests {
  // MARK: Internal

  @Test(arguments: [
    ("onDeck", Palette.onDeck, 9.5),
    ("onDeckSecondary", Palette.onDeckSecondary, 5.9),
    ("warning", Palette.warning, 4.6),
  ])
  func `words read at 4.5 to 1 on the lightest backdrop`(name: String, color: Color, expected: Double) {
    let ratio = Contrast.ratio(Self.channels(of: color), Self.lightest)
    #expect(ratio >= Contrast.minimumTextRatio, "\(name)")
    #expect(ratio >= expected, "\(name)")
  }

  @Test
  func `words read on a chip before a deck is known`() {
    let ratio = Contrast.ratio(Self.channels(of: Palette.onDeck), Self.channels(of: Palette.chipFill))
    #expect(ratio >= Contrast.minimumTextRatio)
  }

  /// The glyph on the orb reads on the orb's brightest and darkest parts: on
  /// the darkest tint a deck can have, on every pack's, and, in its light
  /// shade, on the neutral orb that waits for the deck; at rest and pressed
  /// (#281). The face is drawn, and measured down the glyph's height.
  @Test
  func `the orb's glyph reads at 4.5 to 1 from the top of its face to the foot`() throws {
    let black = DeckTheme(accent: ThemeColor(red: 0, green: 0, blue: 0), gradient: [Self.white])
    let themes = try RepositoryThemes.all().merging(["a black accent": black]) { pack, _ in pack }
    var fills = themes.mapValues { (DeckLook($0).tint.color, DeckLook($0).onTint.color) }
    fills["no deck"] = (Palette.neutralOrb, OrbForeground.light.color)
    for (deck, (fill, glyph)) in fills {
      for dim in [0, OrbPress.dimming] {
        for height in [-0.2, -0.1, 0, 0.1, 0.2] {
          let orb = ZStack { fill; OrbFace(diameter: 100, dim: dim).offset(y: -100 * height) }.frame(
            width: 20,
            height: 20,
          )
          let ground = try Self.drawn(orb.clipped())
          let ratio = try Contrast.ratio(Self.drawn(glyph), ground)
          #expect(ratio >= Contrast.minimumTextRatio, "\(deck), dimmed \(dim), at \(height): \(ratio)")
        }
      }
    }
  }

  /// A notice over the card lies on the scrim, over whatever the card's art
  /// is. White art is the worst there can be: anything darker under the scrim
  /// gives light words more contrast (re: #58).
  @Test(arguments: [("onDeck", Palette.onDeck), ("warning", Palette.warning)])
  func `words read at 4.5 to 1 on the scrim over white art`(name: String, color: Color) {
    let ratio = Contrast.ratio(Self.channels(of: color), Self.over(white: Palette.scrim))
    #expect(ratio >= Contrast.minimumTextRatio, "\(name) reaches \(ratio)")
  }

  /// The words over the card are in the tokens the test above measures, and
  /// not in the system's semantic colours, which have no ratio to compute.
  @Test
  func `everything on the scrim wears a colour that is measured on it`() throws {
    let lines = try Repository.sourceLines("Packages/ChronoTarotKit/Sources/DrawFeature/CardOverlay.swift")
    #expect(!lines.contains { $0.contains("Palette.primaryText") || $0.contains("Palette.secondaryText") })
    let notice = try #require(Repository.block(startingWith: "private func cardNotice(", in: lines))
    #expect(notice.contains(".foregroundStyle(Palette.onDeck)"))
    #expect(lines.contains(".foregroundStyle(Palette.onDeck, Palette.scrim)"), "the info button's symbol")
  }

  /// A sheet's ground is opaque, so nothing behind the sheet, a white card or
  /// a bright orb, changes what its words lie on (re: #58).
  @Test
  func `nothing behind a sheet shows through its ground`() {
    let ground = SheetGround(stops: [DeckTint(red: 0x3B, green: 0x2A, blue: 0x7A)])
    let bare = SheetGround(stops: [])
    let overWhite = Rendered.middleColor(of: ZStack { Palette.onDeck; ground })
    #expect(!overWhite.isEmpty)
    #expect(overWhite == Rendered.middleColor(of: ZStack { Palette.warning; ground }))
    #expect(Rendered.middleColor(of: ZStack { Palette.onDeck; bare }) == [0, 0, 0])
  }

  /// A sheet's words, on the ground of every pack in the repository and of the
  /// lightest gradient a deck can have: the system's own two greys, the
  /// warning, and a button's white label where the system lays the tint on the
  /// ground. Each is drawn, as the screen mixes them.
  @Test
  func `words read at 4.5 to 1 on a sheet's ground, in every deck`() throws {
    let palest = DeckTheme(accent: Self.white, gradient: [Self.white])
    let themes = try RepositoryThemes.all().merging(["a white deck": palest]) { pack, _ in pack }
    #expect(themes.count >= 3)
    for (pack, theme) in themes {
      let look = DeckLook(theme)
      for stop in look.backdrop {
        let ground = SheetGround(stops: [stop])
        let button = ZStack { ground; look.tint.color.opacity(Self.buttonShare) }
        for (name, ratio) in try [
          ("primary", Self.ratio(of: Palette.primaryText, on: ground)),
          ("secondary", Self.ratio(of: Palette.secondaryText, on: ground)),
          ("warning", Self.ratio(of: Palette.warning, on: ground)),
          ("a button's label", Self.ratio(of: Palette.onDeck, on: button)),
        ] {
          #expect(ratio >= Contrast.minimumTextRatio, "\(name) reaches \(ratio) in \(pack)")
        }
      }
    }
  }

  /// Every sheet the app presents lays its content on that ground. A new one
  /// fails here until it does and is counted.
  @Test
  func `every sheet has the ground`() throws {
    let sources = Repository.root.appending(path: "Packages/ChronoTarotKit/Sources")
    let files = try #require(FileManager.default.enumerator(at: sources, includingPropertiesForKeys: nil))
    var grounds: [String: Int] = [:]
    for case let file as URL in files where file.pathExtension == "swift" {
      let lines = try Repository.lines(of: String(contentsOf: file, encoding: .utf8)).filter { !$0.hasPrefix("//") }
      // It stops a pushed page's `scrollTo`, and the line saying how a restore
      // or a purchase ended is then never scrolled to.
      #expect(!lines.contains { $0.contains("presentationBackground") }, "\(file.lastPathComponent)")
      if lines.contains(where: { $0.contains(".sheet(") || $0.contains(".fullScreenCover(") }) {
        grounds[file.lastPathComponent] = lines.count { $0.contains(".sheetGround(") }
      }
    }
    // Draw's card detail, its note editor and Settings; the Journal's
    // editor; a card's art at full width, over any detail page.
    #expect(grounds == ["CardDetailPage.swift": 1, "DrawView.swift": 3, "JournalView.swift": 1])
  }

  // MARK: Private

  /// The share of the tint in the ground the system gives a bordered button,
  /// a little more than measured on watchOS 26.2.
  private static let buttonShare = 0.3

  private static let white = ThemeColor(red: 255, green: 255, blue: 255)

  /// The lightest backdrop: what white is darkened to.
  private static let lightest = InterfaceColors(DeckTheme(
    accent: ThemeColor(red: 0, green: 0, blue: 0),
    gradient: [ThemeColor(red: 255, green: 255, blue: 255)],
  )).surface

  /// The contrast of words in `color` as drawn on `ground`.
  private static func ratio(of color: Color, on ground: some View) throws -> Double {
    try Contrast.ratio(drawn(ZStack { ground; color }), drawn(ground))
  }

  /// The colour `view` draws, in the dark scheme every watch screen has.
  private static func drawn(_ view: some View) throws -> ThemeColor {
    let channels = Rendered.middleColor(of: view.environment(\.colorScheme, .dark))
    try #require(channels.count == 3)
    return ThemeColor(red: channels[0], green: channels[1], blue: channels[2])
  }

  /// What `cover`, a colour seen through, makes of a white ground, mixed in
  /// sRGB as the screen mixes it.
  private static func over(white cover: Color) -> ThemeColor {
    let resolved = cover.resolve(in: EnvironmentValues())
    let share = resolved.opacity
    func channel(_ value: Float) -> UInt8 {
      UInt8(((value * share + 1 - share) * 255).rounded())
    }
    return ThemeColor(red: channel(resolved.red), green: channel(resolved.green), blue: channel(resolved.blue))
  }

  /// A fixed colour's sRGB channels.
  private static func channels(of color: Color) -> ThemeColor {
    let resolved = color.resolve(in: EnvironmentValues())
    func channel(_ value: Float) -> UInt8 {
      UInt8((value * 255).rounded())
    }
    return ThemeColor(red: channel(resolved.red), green: channel(resolved.green), blue: channel(resolved.blue))
  }
}
