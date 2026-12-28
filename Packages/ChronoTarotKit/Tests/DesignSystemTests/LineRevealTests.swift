import SwiftUI
import Testing
import TestSupport
@testable import DesignSystem

/// What decides to scroll a line that says how something ended into view
/// (UX-5). Where the page ends up is SwiftUI's, and the UI tests check it on
/// the watch.
@MainActor
struct LineRevealTests {
  @Test
  func `the line said here is scrolled to, and one said elsewhere is not`() {
    #expect(LineReveal.target("restore.nothing", isVoiceOverOn: false) == "restore.nothing")
    #expect(LineReveal<String>.target(nil, isVoiceOverOn: false) == nil)
  }

  /// A line taller than the page must start in sight, not end there. SwiftUI,
  /// given no anchor, lined up its end on a deck's page (re: #58).
  @Test
  func `the line is read from its first word, at the top of the page`() throws {
    #expect(LineReveal<String>.anchor == .top)
    let lines = try Repository.sourceLines("Packages/ChronoTarotKit/Sources/DesignSystem/LineReveal.swift")
    #expect(lines.contains("page.scrollTo(target, anchor: Self.anchor)"))
    #expect(lines.count { $0.contains("scrollTo(") } == 1)
  }

  /// VoiceOver scrolls to what it reads, so a scroll of the app's own could
  /// take the page from under its cursor.
  @Test
  func `nothing moves the page under VoiceOver`() {
    #expect(LineReveal.target("restore.nothing", isVoiceOverOn: true) == nil)
  }

  @Test
  func `the page glides to it, and with Reduce Motion or a dimmed screen is there at once`() {
    #expect(Motion.animation(forScroll: .turnOver, isLuminanceReduced: false) == .easeInOut(duration: 0.3))
    #expect(Motion.animation(forScroll: .crossFade, isLuminanceReduced: false) == nil)
    #expect(Motion.animation(forScroll: .turnOver, isLuminanceReduced: true) == nil)
  }

  /// Only a change of the count scrolls: not the page's appearing, nor a line
  /// that was there already.
  @Test
  func `only another ending scrolls`() throws {
    let lines = try Repository.sourceLines("Packages/ChronoTarotKit/Sources/DesignSystem/LineReveal.swift")
    #expect(lines.contains("content.onChange(of: endings) {"))
    #expect(!lines.contains { $0.contains("initial: true") || $0.contains("onAppear") || $0.contains(".task") })
  }
}
