import DesignSystem
import Settings
import SwiftUI
import Testing
import TestSupport
@testable import DrawFeature

/// The hint that scrolling puts a card away is for a wearer who seems stuck:
/// a face-up card in plain sight for 8 seconds without a touch. Whatever
/// breaks that quiet ends the hint and begins it again (owner ruling,
/// 2027-01-02).
@MainActor
@Suite(.timeLimit(.minutes(1)))
struct ScrollHintTests {
  // MARK: Internal

  /// Something that breaks the quiet, and lasts until it ends.
  enum Interruption: CaseIterable {
    case press
    case drag
    case sheet
    case page
    case alwaysOn
    case scene
    case notice

    // MARK: Internal

    @MainActor
    func begin(on model: DrawModel) {
      switch self {
      case .press: model.noteTouch(.press, isDown: true)
      case .drag: model.noteTouch(.drag, isDown: true)
      case .sheet: model.showInfo()
      case .page: model.noteOnScreen(false)
      case .alwaysOn: model.noteAlwaysOn(true)
      case .scene: model.noteActive(false)
      case .notice: model.noteCovered(true)
      }
    }

    @MainActor
    func end(on model: DrawModel) {
      switch self {
      case .press: model.noteTouch(.press, isDown: false)
      case .drag: model.noteTouch(.drag, isDown: false)
      case .sheet: model.dismissDetail()
      case .page: model.noteOnScreen(true)
      case .alwaysOn: model.noteAlwaysOn(false)
      case .scene: model.noteActive(true)
      case .notice: model.noteCovered(false)
      }
    }
  }

  @Test
  func `the hint is offered after 8 quiet seconds, and not before`() async throws {
    let clock = StoppingClock(after: 1)
    let model = try await Self.revealed(clock: clock)
    #expect(!model.showsScrollHint, "never right after the draw")
    #expect(model.hintWait.isWaiting)
    await model.offerHintWhenStuck()
    #expect(model.showsScrollHint)
    #expect(model.hint.nudges == 1)
    #expect(await clock.waits.first == .seconds(8))
  }

  @Test
  func `left lying, the card rests with its hint and bounces again after 8 more quiet seconds`() async throws {
    let clock = StoppingClock(after: 3)
    let model = try await Self.revealed(clock: clock)
    await model.offerHintWhenStuck()
    #expect(model.hint.nudges == 3)
    #expect(model.showsScrollHint, "the hint rests on the card between bounces")
    let again = Motion.nudge + .seconds(8)
    #expect(await clock.waits == [.seconds(8), again, again, again])
  }

  @Test(arguments: Interruption.allCases)
  func `whatever breaks the quiet ends the hint at once, and the wait begins again`(
    interruption: Interruption,
  ) async throws {
    let model = try await Self.revealed(clock: StoppingClock(after: 1))
    let first = model.hintWait
    await model.offerHintWhenStuck()
    try #require(model.showsScrollHint)
    interruption.begin(on: model)
    #expect(!model.showsScrollHint, "it ends at once")
    #expect(!model.hintWait.isWaiting, "and no wait runs meanwhile")
    interruption.end(on: model)
    #expect(!model.showsScrollHint, "it does not come straight back")
    #expect(model.hintWait.isWaiting)
    #expect(model.hintWait != first, "the view's task is keyed on it, so it starts the wait again")
  }

  @Test(arguments: Interruption.allCases)
  func `a wait that was broken offers nothing, however it ends`(interruption: Interruption) async throws {
    let clock = StoppingClock(after: 1, holdsFirst: true)
    let model = try await Self.revealed(clock: clock)
    async let waiting: Void = model.offerHintWhenStuck()
    try await waitUntil("the quiet is being waited out") { await clock.isHeld }
    interruption.begin(on: model)
    interruption.end(on: model)
    await clock.release()
    await waiting
    #expect(!model.showsScrollHint)
    #expect(model.hint.nudges == 0)
  }

  @Test
  func `a tap beside the card begins the wait again`() async throws {
    let model = try await Self.revealed(clock: StoppingClock(after: 1))
    await model.offerHintWhenStuck()
    let offered = model.hintWait
    model.noteTapBesideCard()
    #expect(!model.showsScrollHint)
    #expect(model.hintWait.isWaiting && model.hintWait != offered)
  }

  @Test
  func `a sideways swipe leaves the card and the hint, and a vertical one retires it`() async throws {
    let model = try await Self.revealed(clock: StoppingClock(after: 1))
    model.swipeCard(width: 60, height: 10)
    #expect(model.hintWait.isWaiting)
    await model.offerHintWhenStuck()
    #expect(model.showsScrollHint)
    model.swipeCard(width: 10, height: -60)
    #expect(model.phase == .idle)
    await model.draw()
    #expect(model.phase == .revealed)
    #expect(!model.hintWait.isWaiting, "it is retired for good")
  }

  @Test
  func `no wait runs at the draw control, or while a card is on its way`() async throws {
    let model = try DrawModels.fixture(turnClock: InterruptedClock())
    #expect(!model.hintWait.isWaiting)
    await model.draw()
    #expect(model.phase == .morphing)
    #expect(!model.hintWait.isWaiting)
    await model.finishReveal()
    #expect(model.phase == .revealing)
    #expect(!model.hintWait.isWaiting)
    await model.finishReveal()
    #expect(model.hintWait.isWaiting)
    model.requestDraw()
    #expect(!model.hintWait.isWaiting, "a draw was asked for, by Double Tap")
  }

  /// Under quick reveal the phase never changes, so the new card itself must
  /// begin the wait again. A card that left under a finger never said that the
  /// finger came off.
  @Test
  func `a new card begins the wait again, with no finger on it`() async throws {
    let model = try await Self.revealed(clock: StoppingClock(after: 1))
    await model.offerHintWhenStuck()
    let offered = model.hintWait
    model.noteTouch(.press, isDown: true)
    await model.draw()
    #expect(model.phase == .revealed)
    #expect(!model.showsScrollHint)
    #expect(model.hintWait.isWaiting && model.hintWait != offered)
  }

  /// A wearer who learned the earlier hint has its key stored, and is shown
  /// this one all the same.
  @Test
  func `the hint is retired under a key of its own`() {
    #expect(Setting.scrollHintRetired.rawValue == "scrollHintRetired")
    #expect(Setting(rawValue: "swipeHintRetired") == nil, "the earlier hint's key is never read again")
  }

  /// `ImageRenderer` runs no task and makes no gesture, so the wiring is read.
  @Test
  func `the card's view waits, and tells the model of every touch`() throws {
    let view = try Repository.sourceLines("\(Self.sources)/RevealedCardView.swift")
    #expect(view.contains(".task(id: model.hintWait) { await model.offerHintWhenStuck() }"))
    #expect(view
      .contains(".onChange(of: scenePhase, initial: true) { model.noteActive(scenePhase == .active) }"))
    #expect(view.contains(".buttonStyle(CardPressStyle(press: press))"))
    #expect(view.contains("model.noteTouch(.press, isDown: isDown)"))
    let overlay = try Repository.sourceLines("\(Self.sources)/CardOverlay.swift")
    #expect(overlay.contains(".buttonStyle(CardPressStyle(press: press))"), "the info button is on the card too")
    let touches = try Repository.sourceLines("\(Self.sources)/CardTouches.swift")
    #expect(touches.contains(".onChange(of: isDragging) { model.noteTouch(.drag, isDown: isDragging) }"))
    #expect(touches.contains(".onTapGesture(perform: model.noteTapBesideCard)"))
    #expect(touches.contains(".simultaneousGesture(swipe, isEnabled: isOn)"))
    let draw = try Repository.sourceLines("\(Self.sources)/DrawView.swift")
    #expect(draw.contains(".modifier(CardTouches(model: model, isOn: phase != .orb))"))
  }

  /// The bounce lifts what is drawn and never what is touched: each control
  /// lifts its label inside its own content shape.
  @Test(arguments: ["RevealedCardView", "CardOverlay"])
  func `a control's label bounces inside a hit target that stays still`(file: String) throws {
    let lines = try Repository.sourceLines("\(Self.sources)/\(file).swift")
    let still = (".nudged()", ".contentShape(Rectangle())")
    #expect(zip(lines, lines.dropFirst()).contains { $0 == still }, "\(file)")
  }

  /// Hung on the card itself, the bounce moved the notices and not the card
  /// on watchOS 26.2. The Mac draws no frame of the animation and XCUITest
  /// waits for it to end, so only a video shows it, and the arrangement that
  /// moves is pinned here (#280).
  @Test
  func `the card that bounces lies over a still space of its size`() throws {
    let lines = try Repository.sourceLines("\(Self.sources)/RevealedCardView.swift")
    let space = try #require(lines.firstIndex(of: "CardSpace(aspectRatio: reveal.card.aspectRatio)"))
    #expect(lines[space + 1] == ".overlay { card }")
  }

  // MARK: Private

  private static let sources = "Packages/ChronoTarotKit/Sources/DrawFeature"

  /// A model with a card face up, as quick reveal shows it, which waits for a
  /// stuck wearer on `clock`.
  private static func revealed(clock: any Clock<Duration>) async throws -> DrawModel {
    let model = try DrawModels.fixture(settings: InMemorySettingsStore(on: [.quickReveal]), clock: clock)
    await model.draw()
    try #require(model.phase == .revealed)
    return model
  }
}
