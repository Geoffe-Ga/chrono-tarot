import DrawFeature
import JournalFeature

/// What a press of the draw control does once it has opened the app
/// (FR-SYS-5, docs/adr/0034).
extension CompositionRoot {
  /// Brings Draw on screen and asks it for the ordinary draw the orb asks
  /// for, so its view completes and reveals it as any other.
  ///
  /// Draw's own rules answer the rest: a press while a draw runs or a card is
  /// on its way is ignored (FR-DRAW-7), so two quick presses draw one card;
  /// a press while the deck is loading waits for it; and one after the deck
  /// failed draws nothing (FR-DRAW-8). The request is never kept here, so
  /// nothing can ask it again.
  ///
  /// Whatever is presented over the page is put away, except a note being
  /// written: its draft would be lost, so the press is dropped instead, as a
  /// widget's link is.
  ///
  /// The later of a press and a tap on the widget wins, so a press that is not
  /// dropped overtakes a link not yet followed, or whose card is being read.
  func drawFromControl() {
    guard !isWritingNote else {
      return
    }

    navigation.overtakeLinks()
    journal.cancel()
    draw.dismissDetail()
    navigation.selectedArea = .draw
    draw.requestDraw()
  }
}
