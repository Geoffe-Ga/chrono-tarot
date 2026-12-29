import DesignSystem
public import SwiftUI

/// The one note editor (FR-JRN-4), presented as a sheet over Journal entry
/// detail and over Draw's card detail, which AppShell hands it to (ARCH-1,
/// docs/adr/0026).
///
/// The text field opens the system's text input. Under it, how many
/// characters are left, a line when the draft is longer than a note keeps,
/// and a line saying why a write failed (FR-JRN-9). Then Save, Delete Note
/// when there is a note, and Cancel, one under another, so they reflow at
/// every text size (A11Y-2). Cancel, like a swipe down, closes the editor
/// and writes nothing. The note is private, so it is hidden in Always On and
/// once the app is left (`privateNote()`, NFR-8, UX-6). Nothing here animates
/// beyond the system's own sheet and text input (UX-2).
///
/// The screen keeps its model for as long as it shows, so the draft
/// survives the screen being rebuilt, and runs each write in a task of its
/// own (ARCH-8).
public struct NoteEditorScreen: View {
  // MARK: Lifecycle

  /// The editor over `model`.
  public init(model: NoteEditorModel) {
    _model = State(initialValue: model)
  }

  // MARK: Public

  public var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: Spacing.medium) {
        field
        status
        actions
      }
    }
    .task(id: model.requestNumber) { await model.completeRequest() }
    // As it opens, the editor reads the note as the journal holds it, so a
    // copy another editor changed since is never put back by a Save.
    .task { await model.loadStored() }
    .reveals(failureLine, after: model.failureFeedback)
    .sensoryFeedback(Haptics.failed, trigger: model.failureFeedback)
    .accessibilityIdentifier("note.editor")
  }

  // MARK: Internal

  /// The editor's model, which the screen keeps.
  var editor: NoteEditorModel {
    model
  }

  /// How many characters are left, as a sentence with the count formatted
  /// for the locale, which VoiceOver reads as it is (A11Y-1, NFR-7).
  var remainingLine: String {
    JournalCopy.noteRemaining.counting(model.remaining)
  }

  /// The line saying why the last write failed, or `nil`.
  var failureLine: JournalCopy? {
    model.failure.map { NoteEditorModel.failureCopy($0).copy }
  }

  // MARK: Private

  @State private var model: NoteEditorModel

  @Environment(\.dismiss) private var dismiss

  /// Where the wearer writes the note.
  private var field: some View {
    TextField(text: $model.draft, axis: .vertical) { JournalCopy.noteField.text }
      .font(Typography.body)
      .privateNote()
      .accessibilityHint(JournalCopy.noteFieldHint.text)
      .accessibilityIdentifier("note.field")
  }

  /// The characters left, a cut draft and a failed write.
  @ViewBuilder
  private var status: some View {
    Text(verbatim: remainingLine)
      .font(Typography.caption)
      .foregroundStyle(Palette.secondaryText)
      .fixedSize(horizontal: false, vertical: true)
      .accessibilityIdentifier("note.remaining")
    if model.wasShortened {
      JournalCopy.noteShortened
        .text
        .font(Typography.caption)
        .foregroundStyle(Palette.warning)
        .fixedSize(horizontal: false, vertical: true)
        .accessibilityIdentifier("note.shortened")
    }
    if let failureLine {
      failureLine
        .text
        .font(Typography.caption)
        .foregroundStyle(Palette.warning)
        .fixedSize(horizontal: false, vertical: true)
        .accessibilityIdentifier("note.failure")
        .revealed(as: failureLine)
    }
  }

  /// Save, Delete Note and Cancel, one under another.
  @ViewBuilder
  private var actions: some View {
    Button(action: model.requestSave) { JournalCopy.saveNote.text.deckLabel(on: .backdrop) }
      .disabled(!model.canSave)
      .accessibilityIdentifier("note.save")
    if model.stored != nil {
      Button(role: .destructive, action: model.requestDelete) { JournalCopy.deleteNote.text }
        .tint(Palette.destructive)
        .disabled(!model.canDelete)
        .accessibilityIdentifier("note.delete")
    }
    Button { dismiss() } label: { JournalCopy.cancel.text.deckLabel(on: .backdrop) }
      .accessibilityIdentifier("note.cancel")
  }
}
