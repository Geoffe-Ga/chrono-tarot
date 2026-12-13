#if DEBUG
import CoreGraphics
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

  /// The override writes the value the features read through
  /// `\.accessibilityReduceMotion`, so their reveal and morph become
  /// cross-fades (UX-2).
  @Test
  func `on, the override makes the features read Reduce Motion on`() {
    var environment = EnvironmentValues()
    #expect(!environment.accessibilityReduceMotion, "a new environment starts with Reduce Motion off")
    ReduceMotionLaunch.apply(isOn: true, to: &environment)
    #expect(environment.accessibilityReduceMotion)
    #expect(RevealStyle(reduceMotion: environment.accessibilityReduceMotion) == .crossFade)
    #expect(MorphStyle(reduceMotion: environment.accessibilityReduceMotion) == .crossFade)
  }

  /// Off, the override changes nothing: the wearer's own setting passes
  /// through either way, and the argument never turns Reduce Motion off.
  @Test(arguments: [false, true])
  func `off, the override leaves the wearer's setting as it is`(wearer: Bool) {
    var environment = EnvironmentValues()
    environment[keyPath: ReduceMotionLaunch.setting] = wearer
    ReduceMotionLaunch.apply(isOn: false, to: &environment)
    #expect(environment.accessibilityReduceMotion == wearer)
  }

  @Test
  func `on, the override keeps Reduce Motion on when the wearer has it on`() {
    var environment = EnvironmentValues()
    environment[keyPath: ReduceMotionLaunch.setting] = true
    ReduceMotionLaunch.apply(isOn: true, to: &environment)
    #expect(environment.accessibilityReduceMotion)
  }

  /// Drawn off screen, a view under the modifier reads Reduce Motion on
  /// through the environment, as the features' views do, and only when the
  /// modifier is on.
  @Test
  func `a view drawn under the modifier reads Reduce Motion as the launch set it`() throws {
    let on = try #require(Rendered.size(of: MotionSizedView().modifier(ReduceMotionLaunch(isOn: true))))
    let off = try #require(Rendered.size(of: MotionSizedView().modifier(ReduceMotionLaunch(isOn: false))))
    #expect(on.width == MotionSizedView.crossFadeWidth)
    #expect(off.width == MotionSizedView.turnOverWidth)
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

  /// A view as wide as the reveal style it reads from the environment says.
  private struct MotionSizedView: View {
    // MARK: Internal

    static let turnOverWidth: CGFloat = 10
    static let crossFadeWidth: CGFloat = 20

    var body: some View {
      let style = RevealStyle(reduceMotion: reduceMotion)
      Rectangle().frame(width: style == .crossFade ? Self.crossFadeWidth : Self.turnOverWidth, height: 10)
    }

    // MARK: Private

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
  }
}

private extension ReduceMotionLaunch {
  /// What the modifier does to `environment`: it writes its setting with
  /// Reduce Motion as the launch decides, given the wearer's.
  static func apply(isOn: Bool, to environment: inout EnvironmentValues) {
    let wearer = environment[keyPath: setting]
    environment[keyPath: setting] = reducesMotion(wearer: wearer, isOn: isOn)
  }
}
#endif
