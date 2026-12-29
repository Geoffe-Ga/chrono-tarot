public import Foundation
public import Journal
public import Observation
import TarotCore

/// The one note editor's state (FR-JRN-4): the draft, and the save or
/// delete under way. Journal entry detail and Draw's card detail both
/// present it, Draw through AppShell (ARCH-1, docs/adr/0026).
///
/// The draft lives only as long as the editor. A dismissal, by a swipe down
/// or Cancel, drops the editor and its draft with it and writes nothing, so
/// reopening shows the note as stored (Wrist Arcana's defect, docs/SPEC.md
/// 2.3). A save writes through the store, which cleans the note
/// (`NoteSanitizer`), and hands the entry as saved to `onSaved`, whose owner
/// closes the editor and plays the success haptic. A write that fails keeps
/// the editor open with its draft, says why on screen and to VoiceOver, and
/// counts a failure for the haptic (FR-JRN-9, ARCH-9).
///
/// The view asks for a write with ``requestSave()`` or ``requestDelete()``
/// and runs it in a task keyed on ``requestNumber`` (ARCH-8).
@MainActor
@Observable
public final class NoteEditorModel: Identifiable {
  // MARK: Lifecycle

  /// An editor of the note of the entry with `entryID`, starting from
  /// `note`, that writes to `store`, announces a failure through
  /// `announce`, which posts to VoiceOver unless a test records it instead,
  /// and hands each entry saved to `onSaved`.
  public init(
    store: any JournalStore,
    entryID: UUID,
    note: String?,
    announce: @escaping @MainActor (JournalAnnouncement) -> Void = { $0.post() },
    onSaved: @escaping @MainActor (JournalEntry) -> Void,
  ) {
    self.store = store
    self.entryID = entryID
    self.stored = note
    self.draft = note ?? ""
    self.announce = announce
    self.onSaved = onSaved
  }

  // MARK: Public

  /// A write the editor can ask for.
  public enum Write: Hashable, Sendable {
    /// Save the draft as the note.
    case save

    /// Delete the note.
    case delete
  }

  /// The entry whose note this is.
  public let entryID: UUID

  /// The note as the wearer is writing it, uncleaned.
  public var draft: String

  /// The note as stored, as far as the editor knows.
  public private(set) var stored: String?

  /// The write asked for and not yet finished, or `nil`.
  public private(set) var request: Write?

  /// How many writes have been asked for. The view keys the task that runs
  /// each one on it.
  public private(set) var requestNumber = 0

  /// Why the last write failed, or `nil` when it did not.
  public private(set) var failure: JournalError?

  /// How many writes have failed. The view plays the failure haptic each
  /// time it rises (UX-5).
  public private(set) var failureFeedback = 0

  /// Whether a write is under way.
  public var isSaving: Bool {
    request != nil
  }

  /// Whether Save is offered: when no write runs, and the draft, cleaned,
  /// differs from the note stored.
  public var canSave: Bool {
    !isSaving && NoteSanitizer.note(from: draft) != stored
  }

  /// Whether Delete Note is offered: when no write runs and a note is
  /// stored.
  public var canDelete: Bool {
    !isSaving && stored != nil
  }

  /// How many characters the draft leaves of the limit once cleaned, each
  /// emoji or accented letter counting once.
  public var remaining: Int {
    NoteSanitizer.remaining(after: draft)
  }

  /// Whether the draft is longer than the limit, so only its start is
  /// kept.
  public var wasShortened: Bool {
    NoteSanitizer.wasShortened(draft)
  }

  /// Asks to save the draft as it is now, if Save is offered. What is typed
  /// while the save runs is not part of it (re: #199).
  public func requestSave() {
    guard canSave else {
      return
    }

    draftToSave = draft
    ask(.save)
  }

  /// Asks to delete the note, if Delete Note is offered.
  public func requestDelete() {
    guard canDelete else {
      return
    }

    ask(.delete)
  }

  /// Reads the note as the journal holds it now, which the screen does as
  /// it opens. Draw's card detail and the Journal's entry detail each open
  /// the editor on their own copy of the note, and either may be stale, so
  /// the editor starts from the stored note, and a Save never puts back the
  /// text another editor replaced. A draft the wearer has already changed is
  /// kept, and a save that lands while the note is read is newer than what
  /// the read answers, so the read then changes nothing. An entry the
  /// journal no longer holds, or a read that fails,
  /// leaves the editor as it opened: a read is no write, and the save
  /// reports what fails (FR-JRN-9).
  public func loadStored() async {
    let opened = draft
    let savesBefore = savesLanded
    guard
      case let .success(held) = await store.held([entryID]),
      let entry = held.first,
      savesLanded == savesBefore
    else {
      return
    }

    let unchanged = draft == opened && opened == (stored ?? "")
    stored = entry.note
    if unchanged {
      draft = entry.note ?? ""
    }
  }

  /// Runs the write asked for, if one was asked for and none is running.
  public func completeRequest() async {
    guard let request, !inFlight else {
      return
    }

    inFlight = true
    defer {
      inFlight = false
      self.request = nil
    }
    do {
      let entry = try await store.setNote(request == .save ? draftToSave : nil, forEntry: entryID)
      stored = entry.note
      savesLanded += 1
      failure = nil
      onSaved(entry)
    } catch {
      failure = error
      failureFeedback += 1
      announce(Self.failureCopy(error))
    }
  }

  // MARK: Internal

  /// What the editor says for a write that failed with `error`: that the
  /// entry is gone, or that the note could not be saved.
  static func failureCopy(_ error: JournalError) -> JournalAnnouncement {
    error == .missing ? .entryGone : .saveFailed
  }

  // MARK: Private

  private let store: any JournalStore
  private let announce: @MainActor (JournalAnnouncement) -> Void
  private let onSaved: @MainActor (JournalEntry) -> Void

  /// Whether a write is in the store now, so a second completion cannot
  /// start another.
  @ObservationIgnored private var inFlight = false

  /// The draft as it was when Save was last tapped, which the save writes.
  @ObservationIgnored private var draftToSave = ""

  /// How many saves have landed, so a read of the stored note can tell it
  /// answered from before one.
  @ObservationIgnored private var savesLanded = 0

  private func ask(_ write: Write) {
    request = write
    requestNumber += 1
  }
}
