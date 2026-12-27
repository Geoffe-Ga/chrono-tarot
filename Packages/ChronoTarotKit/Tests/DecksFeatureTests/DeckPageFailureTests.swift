import DeckLibrary
import Testing
@testable import DecksFeature

/// A deck's page when its deck cannot be read, and when its task is
/// cancelled, which is no failure.
@MainActor
struct DeckPageFailureTests {
  @Test
  func `a page whose deck cannot be read says so`() async {
    let model = DecksModel(library: ScriptedDeckChoosing())
    await model.load()
    model.open("locked")
    await model.loadPage()
    #expect(model.page == .failed)
    model.closePage()
    model.open("locked")
    #expect(model.page == .loading, "opening it again tries again")
  }

  @Test
  func `a page task cancelled as the page closes is no failure`() async {
    let model = DecksModel(library: ScriptedDeckChoosing())
    await model.load()
    model.open("locked")
    let task = Task { await model.loadPage() }
    task.cancel()
    await task.value
    #expect(model.page == .loading)
  }
}
