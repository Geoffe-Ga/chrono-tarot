import DesignSystem
import SwiftUI
import TarotCore

/// Card detail (FR-DRAW-6), on the detail page Draw shares with Reference
/// (owner ruling 4 on #27): the art beside the name and the orientation,
/// then a card of the day's moon-phase stamp (FR-DAY-4), the meaning for
/// that orientation with its keywords as glass chips,
/// the note, the note action, and Done.
///
/// Done sits at the foot, not above the art: there it would push the meaning
/// below the screen on the 40 mm watch (S1, owner ruling on #36,
/// 2026-12-12), and the sheet's own close button already sits at the top.
///
/// The note action reads Add Note, or Edit Note when there is a note, and
/// opens the note editor. A card that was not saved has no entry to note, so
/// its action stays disabled and VoiceOver's hint says why. The note wraps
/// rather than truncates (A11Y-2) and is private, so it is hidden in
/// Always On and once the app is left (NFR-8, UX-6).
struct CardDetailView: View {
  // MARK: Internal

  /// The card shown.
  let detail: CardDetail

  /// The card's note, or `nil` for none.
  let note: String?

  /// Whether the art is open at the full width of the screen.
  @Binding var isArtOpen: Bool

  /// Opens the note editor, or `nil` when the card was not saved and so
  /// cannot take a note.
  let editNote: (() -> Void)?

  /// Closes detail and returns to the revealed card.
  let done: () -> Void

  /// A card of the day's moon-phase stamp, or `nil` for an ordinary draw
  /// (FR-DAY-4).
  var stamp: MoonPhaseStamp? {
    detail.stamp.map { MoonPhaseStamp(name: DrawCopy.moonPhase($0).text, symbolName: $0.symbolName) }
  }

  /// The note action's title: Edit Note on a card with a note, Add Note on
  /// one without.
  var noteActionCopy: DrawCopy {
    note == nil ? .addNote : .editNote
  }

  /// The card's art, lying the way the card was drawn: a reversed card's
  /// turned a half turn, as the reveal left it, and still (owner ruling 3 on
  /// #29). The heading beside it reads the name and the orientation.
  ///
  /// A card of the day whose deck is gone has a placeholder instead, which
  /// VoiceOver reads as unavailable, as the Journal's entry detail does.
  var art: CardDetailArt {
    guard let imageURL = detail.imageURL else {
      return .placeholder(
        aspectRatio: detail.aspectRatio,
        isReversed: detail.isReversed,
        tint: [],
        unavailableLabel: DrawCopy.artUnavailable.string,
      )
    }

    return CardDetailArt(imageURL: imageURL, aspectRatio: detail.aspectRatio, isReversed: detail.isReversed)
  }

  /// The art at the full width of the screen, read as the revealed card is.
  var enlargement: CardArtEnlargement {
    CardArtEnlargement(
      isOpen: $isArtOpen,
      buttonLabel: DrawCopy.enlargeArt.string,
      cardLabel: detail.accessibilityLabel,
    )
  }

  /// VoiceOver's hint on the note action: why it is disabled, or nothing
  /// when it works, since its title says what it does.
  var noteHint: Text {
    editNote == nil ? DrawCopy.addNoteHint.text : Text(verbatim: "")
  }

  var body: some View {
    CardDetailPage(art: art, enlargement: enlargement) {
      heading
    } content: {
      if let stamp {
        stamp
          .font(Typography.caption)
          .foregroundStyle(Palette.secondaryText)
          .accessibilityIdentifier("draw.detail.stamp")
      }
      CardMeaning(heading: nil, text: detail.meaning, keywords: detail.keywords)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("draw.detail.meaning")
      if let note {
        noteText(note)
      }
      noteAction
      doneAction
    }
    .accessibilityIdentifier("draw.detail")
  }

  /// The note, under its heading, read-only, wrapping and private.
  func noteText(_ note: String) -> some View {
    VStack(alignment: .leading, spacing: Spacing.small) {
      DrawCopy.noteHeading
        .text
        .font(Typography.heading)
        .foregroundStyle(Palette.primaryText)
        .accessibilityAddTraits(.isHeader)
      Text(verbatim: note)
        .font(Typography.body)
        .foregroundStyle(Palette.primaryText)
        .fixedSize(horizontal: false, vertical: true)
        .privateNote()
        .accessibilityIdentifier("draw.detail.noteText")
    }
  }

  // MARK: Private

  /// Done, back to the revealed card. It is an inline button at the foot of
  /// the content rather than a toolbar item: watchOS hosts a toolbar item in
  /// nested wrappers that each take its identifier, so it would not be one
  /// element to find or to focus.
  private var doneAction: some View {
    Button(action: done) { DrawCopy.detailDone.text.deckLabel(on: .backdrop) }
      .accessibilityIdentifier("draw.detail.done")
  }

  /// The card's name and which way up it lies. VoiceOver reads the spoken
  /// name, so an untitled card is read by its position's name.
  private var heading: some View {
    CardDetailHeading(details: [CardDetailHeadingDetail(detail.orientationCopy.text)]) {
      Text(verbatim: detail.name)
        .accessibilityLabel(Text(verbatim: detail.spokenName))
        .accessibilityAddTraits(.isHeader)
        .accessibilityIdentifier("draw.detail.title")
    }
  }

  /// Add Note or Edit Note, which opens the note editor, disabled for a
  /// card that was not saved, with a hint saying why.
  private var noteAction: some View {
    Button {
      editNote?()
    } label: {
      Label { noteActionCopy.text } icon: { Image(systemName: "square.and.pencil") }
        .deckLabel(on: .backdrop)
    }
    .disabled(editNote == nil)
    .accessibilityHint(noteHint)
    .accessibilityIdentifier("draw.detail.note")
  }
}
