import Settings
import SwiftUI
import Testing
import TestSupport
@testable import DecksFeature

/// The Settings screen lays out before and after it loads, so no layout path
/// is left unbuilt (QE-9), and its toggles go through the model (#125).
@MainActor
struct SettingsViewTests {
  // MARK: Internal

  @Test
  func `the settings view lays out before and after loading`() async {
    let model = SettingsModel(store: InMemorySettingsStore(on: [.reversals]))
    _ = Self.view(model).body
    await model.load()
    _ = Self.view(model).body
    #expect(model.reversals)
  }

  @Test
  func `each toggle shows its setting, and a flip is a change the model saves`() async {
    let store = InMemorySettingsStore(on: [.quickReveal])
    let model = SettingsModel(store: store)
    let view = Self.view(model)
    await model.load()
    #expect(!view.toggle(.reversals).wrappedValue)
    #expect(view.toggle(.quickReveal).wrappedValue)
    view.toggle(.reversals).wrappedValue = true
    view.toggle(.quickReveal).wrappedValue = false
    #expect(view.toggle(.reversals).wrappedValue)
    #expect(!view.toggle(.quickReveal).wrappedValue)
    await model.save()
    #expect(await store.isOn(.reversals))
    #expect(await !store.isOn(.quickReveal))
  }

  /// The wiring a rendered view cannot show: About is a page of its own, and
  /// Settings opens on its list whatever covered it when it closed.
  @Test
  func `the list ends with About, and Settings never opens on it`() throws {
    let lines = try Repository.sourceLines("Packages/ChronoTarotKit/Sources/DecksFeature/SettingsView.swift")
    let list = try #require(Repository.block(startingWith: "private var settings", in: lines))
    let decks = try #require(list.firstIndex(of: "DecksSection(model: decks)"))
    #expect(lines[decks + 1] == "AboutRow(open: about.open)")
    #expect(lines[decks + 2] == "}", "nothing follows it")
    #expect(lines.contains(".onAppear { about.openOnList() }"))
  }

  // MARK: Private

  private static func view(_ model: SettingsModel) -> SettingsView {
    SettingsView(
      model: model,
      decks: DecksModel(library: ScriptedDeckChoosing()),
      about: AboutModel(version: "1.0", library: ScriptedDeckCrediting()),
    )
  }
}
