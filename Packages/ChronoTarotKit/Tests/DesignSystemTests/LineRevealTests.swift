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

  /// Given no anchor, SwiftUI scrolls as little as shows the whole target. So
  /// a line that fits leaves Buy clear of the back button, and one taller than
  /// the page, whose target is as tall as the page, starts at its first word
  /// (re: #58).
  @Test
  func `a line that fits is shown whole, and a taller one from its first word`() throws {
    #expect(RevealTarget<String>.height(line: 60, room: 140) == 60)
    #expect(RevealTarget<String>.height(line: 200, room: 140) == 140)
    let lines = try Repository.sourceLines("Packages/ChronoTarotKit/Sources/DesignSystem/LineReveal.swift")
    #expect(lines.contains("page.scrollTo(target)"), "a list finds only its rows")
    #expect(lines.contains("page.scrollTo(RevealTarget.Identity(line: target))"))
    #expect(lines.count { $0.contains("scrollTo(") } == 2)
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
