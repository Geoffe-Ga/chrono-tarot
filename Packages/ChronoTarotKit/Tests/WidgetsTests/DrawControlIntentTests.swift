import AppIntents
import SwiftUI
import Testing
import TestSupport
@testable import Widgets

/// The draw control's intent and face (FR-SYS-5, docs/adr/0034). What a
/// press does in the app is tested in AppShell.
@MainActor
struct DrawControlIntentTests {
  // MARK: Internal

  /// Performed as an `AppIntent`, through the protocol, so it is this
  /// intent's `perform()` that is tested and not `OpenIntent`'s own.
  @Test
  func `a press asks once, for Draw, and needs no choice from the wearer`() async throws {
    var asked = 0
    let intent = DrawControlIntent(manager: AppDependencyManager())
    intent.requests = DrawControlRequests { asked += 1 }
    #expect(intent.target == .draw)
    try await Self.run(intent)
    #expect(asked == 1)
  }

  /// The system runs an intent of a control in the widget extension unless
  /// it opens the app, and the extension cannot draw.
  @Test
  func `the intent opens the app, and Shortcuts does not offer it beside Draw a card`() {
    #expect(DrawControlIntent.openAppWhenRun)
    #expect(!DrawControlIntent.isDiscoverable)
  }

  @Test
  func `the system reads the control's words from the module's catalog`() throws {
    let area = try #require(DrawControlTarget.caseDisplayRepresentations[.draw])
    let shown: [(LocalizedStringResource, WidgetCopy)] = [
      (DrawControlLabel.name, .drawControlName),
      (DrawControlLabel.summary, .drawControlSummary),
      (DrawControlTarget.typeDisplayRepresentation.name, .drawControlTarget),
      (area.title, .drawControlTargetDraw),
    ]
    for (resource, line) in shown {
      #expect(resource.key == line.rawValue)
      #expect(String(localized: resource) == WidgetCopyTests.drafted[line])
    }
  }

  @Test
  func `the label draws a symbol beside its name`() throws {
    let label = try #require(Rendered.size(of: DrawControlLabel().labelStyle(.titleAndIcon)))
    let name = try #require(Rendered.size(of: WidgetCopy.drawControlName.text))
    #expect(label.width > name.width)
    let symbol = Rendered.size(of: Image(systemName: DrawControlLabel.symbol))
    #expect(symbol != Rendered.size(of: Image(systemName: "no.such.symbol")), "the symbol exists")
  }

  /// `ControlWidget` needs macOS 26, so the control is in the extension,
  /// whose source is read. The kind is stored by the system wherever the
  /// wearer has put the control, so it never changes.
  @Test
  func `the extension offers the control beside the widget, and its button only opens the app`() throws {
    #expect(DrawControlLabel.kind == "DrawCard")
    let folder = "App/ChronoTarot Widgets"
    let bundle = try Repository.sourceLines("\(folder)/ChronoTarotWidgets.swift")
    let offered = try #require(Repository.block(startingWith: "var body: some Widget {", in: bundle))
    #expect(offered.contains("CardOfTheDayWidget()"))
    #expect(offered.contains("DrawControl()"))
    let control = try Repository.sourceLines("\(folder)/DrawControl.swift")
    #expect(control.contains("StaticControlConfiguration(kind: DrawControlLabel.kind) {"))
    #expect(control.contains("ControlWidgetButton(action: DrawControlIntent()) {"))
    #expect(control.contains(".displayName(DrawControlLabel.name)"))
    #expect(control.contains(".description(DrawControlLabel.summary)"))
  }

  // MARK: Private

  private static func run(_ intent: some AppIntent) async throws {
    _ = try await intent.perform()
  }
}
