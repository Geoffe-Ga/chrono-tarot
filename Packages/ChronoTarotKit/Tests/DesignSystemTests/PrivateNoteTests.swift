import DesignSystem
import Foundation
import SwiftUI
import Testing
import TestSupport

/// What hides a wearer's note (NFR-8, UX-6, re: #199): the app itself, as
/// soon as it is no longer the active app, and the system, in Always On.
@MainActor
struct PrivateNoteTests {
  // MARK: Internal

  /// Apple documents no redaction for the app switcher, so the app hides the
  /// note before the system takes the snapshot shown there.
  @Test(arguments: [ScenePhase.inactive, .background])
  func `a note is hidden once the app is not active`(away: ScenePhase) throws {
    #expect(try Self.pixels(Self.note, in: away) != Self.pixels(Self.note, in: .active))
  }

  /// Hidden, two notes of one shape look alike, so what is drawn says
  /// nothing of the words.
  @Test(arguments: [ScenePhase.inactive, .background])
  func `a hidden note's words cannot be told from another's`(away: ScenePhase) throws {
    let other = Text(verbatim: "iiii")
    let same = Text(verbatim: "iiil")
    #expect(try Self.pixels(other.privateNote(), in: .active) != Self.pixels(same.privateNote(), in: .active))
    #expect(try Self.pixels(other.privateNote(), in: away) == Self.pixels(same.privateNote(), in: away))
  }

  @Test
  func `a note shows while the app is active, and the system can still hide it`() throws {
    let plain = Text(verbatim: "A private thought.")
    #expect(try Self.pixels(Self.note, in: .active) == Self.pixels(plain, in: .active))
    #expect(try Self.pixels(Self.note.redacted(reason: .privacy), in: .active) != Self.pixels(plain, in: .active))
  }

  @Test
  func `hiding a note does not move what is around it`() throws {
    let shown = try #require(Rendered.size(of: Self.note.environment(\.scenePhase, .active), width: Self.width))
    let hidden = try #require(Rendered.size(of: Self.note.environment(\.scenePhase, .background), width: Self.width))
    #expect(shown == hidden)
  }

  /// A new place that shows a note must not mark it with the system's
  /// modifier alone, which leaves it readable in the app switcher. The
  /// widgets are not the app: their card is private, and has no app to leave.
  @Test
  func `nothing but the shared modifier marks a note private`() throws {
    let sources = Repository.root.appending(path: "Packages/ChronoTarotKit/Sources")
    let names = try FileManager.default
      .subpathsOfDirectory(atPath: sources.path(percentEncoded: false))
      .filter { $0.hasSuffix(".swift") && !$0.hasPrefix("Widgets/") }
    var marked: [String] = []
    var hidden: [String] = []
    for name in names {
      let source = try String(contentsOf: sources.appending(path: name), encoding: .utf8)
      if source.contains(".privacySensitive(") {
        marked.append(name)
      }
      if source.contains(".privateNote()") {
        hidden.append(name)
      }
    }
    #expect(marked == ["DesignSystem/PrivateNote.swift"])
    #expect(hidden.sorted() == [
      "DrawFeature/CardDetailView.swift",
      "JournalFeature/JournalDetailNote.swift",
      "JournalFeature/JournalRow.swift",
      "JournalFeature/NoteEditorScreen.swift",
    ])
  }

  // MARK: Private

  private static let width = 160.0

  private static var note: some View {
    Text(verbatim: "A private thought.").privateNote()
  }

  /// The pixels `view` draws while the app is in `phase`.
  private static func pixels(_ view: some View, in phase: ScenePhase) throws -> Data {
    let renderer = ImageRenderer(content: view.frame(width: width).environment(\.scenePhase, phase))
    let image = try #require(renderer.cgImage)
    return try #require(image.dataProvider?.data as Data?)
  }
}
