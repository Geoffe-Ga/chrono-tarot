#if DEBUG
import DesignSystem
import Foundation
import Journal
import Settings
import SwiftUI
import Testing
import TestSupport
@testable import AppShell

/// The Debug-only launch argument that turns Reduce Motion on for a UI test
/// (QE-8, re: #188). The root reads it once and sets the Reduce Motion every
/// view below it reads, so no feature has a flag of its own (UX-2). Release
/// compiles it out, and the archive guard proves it.
@MainActor
struct ReduceMotionLaunchTests {
  // MARK: Internal

  @Test
  func `without the argument the root leaves Reduce Motion to the wearer`() {
    #expect(!DebugLaunchHooks.reducesMotion(arguments: ["ChronoTarot"]))
    #expect(!DebugLaunchHooks.reducesMotion(arguments: ["ChronoTarot", DebugLaunchHooks.holdReveal]))
  }

  @Test
  func `with the argument the root turns Reduce Motion on`() {
    #expect(DebugLaunchHooks.reducesMotion(arguments: ["ChronoTarot", DebugLaunchHooks.reduceMotion]))
    #expect(DebugLaunchHooks.reduceMotion == "-ChronoTarotUITestReduceMotion")
  }

  /// A root built by hand, as every test builds one, never reduces motion:
  /// only `CompositionRoot.live()` reads the launch arguments (ARCH-6).
  @Test
  func `a root built by hand leaves Reduce Motion to the wearer`() throws {
    let root = try CompositionRoot(
      generator: SeededGenerator(seed: 7),
      deckSource: FixtureDeckSource.fixtures("fixture-deck"),
      journal: InMemoryJournalStore(),
      settings: InMemorySettingsStore(),
      clock: ImmediateClock(),
      turnClock: ImmediateClock(),
      makeID: SequentialIDs().next,
      timeZone: { .gmt },
      now: { Date(timeIntervalSince1970: 0) },
      calendar: Calendar(identifier: .gregorian),
    )
    #expect(!root.reducesMotion)
  }

  /// Drawn off screen with the wearer's Reduce Motion off, a view under the
  /// modifier reads Reduce Motion on, as the features' views read it, only
  /// when the launch turned the override on.
  @Test
  func `a view drawn under the modifier reads Reduce Motion as the launch set it`() throws {
    let on = try #require(Rendered.size(of: MotionSizedView().modifier(ReduceMotionLaunch(isOn: true))))
    let off = try #require(Rendered.size(of: MotionSizedView().modifier(ReduceMotionLaunch(isOn: false))))
    #expect(on.width == MotionSizedView.crossFadeWidth)
    #expect(off.width == MotionSizedView.turnOverWidth)
  }

  /// With the wearer's own Reduce Motion on, the modifier never turns it
  /// off, whether the launch turned the override on or not: a Debug build
  /// keeps the wearer's setting (UX-2).
  @Test(arguments: [false, true])
  func `a view drawn under the modifier keeps the wearer's Reduce Motion on`(isOn: Bool) throws {
    let view = MotionSizedView()
      .modifier(ReduceMotionLaunch(isOn: isOn))
      .environment(\._accessibilityReduceMotion, true)
    let size = try #require(Rendered.size(of: view))
    #expect(size.width == MotionSizedView.crossFadeWidth)
  }

  /// The probe a UI test reads is laid over the root only when the launch
  /// turned the override on, so a Debug build launched without the argument
  /// adds no element to the accessibility tree. The probe draws nothing, so
  /// this reads the modifier's source: its one probe sits under `if isOn`.
  @Test
  func `the probe is laid over the root only when the override is on`() throws {
    let lines = try String(contentsOf: Self.modifierSource, encoding: .utf8).split(separator: "\n")
    let code = lines.filter { !$0.trimmingCharacters(in: .whitespaces).hasPrefix("//") }.joined(separator: "\n")
    #expect(code.matches(of: /ReduceMotionProbe\(\)/).count == 1, "the modifier lays one probe")
    #expect(code.contains(/if isOn \{\s*ReduceMotionProbe\(\)\s*\}/), "the probe sits under `if isOn`")
  }

  /// The probe a UI test reads names the reveal style the features would
  /// choose, so the UI test checks the decision rather than the argument.
  @Test
  func `the probe names the reveal style the features choose`() {
    #expect(ReduceMotionProbe.value(for: .crossFade) == "cross-fade")
    #expect(ReduceMotionProbe.value(for: .turnOver) == "turn over")
    #expect(ReduceMotionProbe.identifier == "debug.revealStyle")
  }

  // MARK: Private

  /// The modifier's source, as written in the repository.
  private static let modifierSource = Repository.root
    .appending(path: "Packages/ChronoTarotKit/Sources/AppShell/Live/ReduceMotionLaunch.swift")
}
#endif
