import DrawService

/// The card of the day on Draw (docs/SPEC.md 7.5, docs/adr/0032).
///
/// Reading and drawing are kept apart: ``refreshCardOfTheDay()`` runs at
/// launch, when Draw comes on screen and when the day may have turned, and
/// can only read. A card is drawn only when the wearer taps the invitation
/// (FR-DAY-3).
public extension DrawModel {
  /// Asks the journal again whether today has a card, so the control beside
  /// the gear invites or shows it. It never draws, and never touches the
  /// card on show, which stays until the wearer puts it away. If the journal
  /// cannot be read the control claims nothing.
  func refreshCardOfTheDay() async {
    dailyReads += 1
    let read = dailyReads
    let status: DailyStatus
    do {
      let today = try await service.cardOfTheDay(now: now(), calendar: calendar)
      status = today.map { .drawn($0.moonPhase) } ?? .invitation
    } catch {
      status = .unknown
    }
    // Overtaken: a later read, or a card drawn meanwhile, knows better.
    guard read == dailyReads else {
      return
    }

    dailyStatus = status
    if status != .unknown {
      showsDailyUnreadable = false
    }
  }

  /// The control beside the gear: draws today's card if the control invited
  /// the wearer to, and otherwise shows it. It is ignored while a draw runs
  /// or a card is on show, and after the deck failed to load. The view
  /// answers it with `completeRequestedDraw()`.
  func requestCardOfTheDay() {
    guard phase == .idle else {
      return
    }

    request(dailyStatus == .invitation ? .drawDaily : .showDaily)
  }

  /// Entries were deleted in the Journal, and today's card may be one of
  /// them, so a read of it still running gives way to a new one (re: #242).
  /// The card on show stays until the wearer puts it away.
  func entriesDeletedInJournal() {
    journalDeletes += 1
  }

  /// Says that the journal could not answer for today's card, on screen, to
  /// VoiceOver and as a haptic (FR-JRN-9). Nothing was drawn.
  func noteDailyUnreadable() {
    noteDaily(.unknown)
    showsDailyUnreadable = true
    dailyFailures += 1
    announce(.dailyUnreadable)
  }
}

extension DrawModel {
  /// Answers a tap on the invitation: draws today's card and reveals it as
  /// any draw is (UX-1), or, if today turns out to have one already, shows
  /// that one, unless it was deleted before it could be shown: the control
  /// then invites again, and this tap draws no other. If entries were deleted
  /// while a card was drawn, that card is shown, and the journal is asked
  /// whether today still has it (re: #242).
  func completeDailyDraw(quickly: Bool) async {
    let changes = deckChanges
    let deletesBefore = journalDeletes
    do {
      let card = try await service.drawCardOfTheDay(now: now(), calendar: calendar)
      guard card.isNew || journalDeletes == deletesBefore else {
        await completeDailyShow()
        return
      }

      show(card, quickly: quickly, deckUnchanged: changes == deckChanges)
      if journalDeletes != deletesBefore {
        await refreshCardOfTheDay()
      }
    } catch {
      switch error {
      case .deckUnavailable: noteDeckFailure()
      case .journalUnreadable: noteDailyUnreadable()
      }
    }
  }

  /// Answers a tap on the control when it offered no draw: shows today's
  /// card, asked for again now, so a card whose day has ended or that was
  /// deleted is never shown as today's. If there is none the control invites
  /// from now on, and only a tap on that invitation draws (FR-DAY-3). A card
  /// read while entries were deleted in the Journal may be gone, so it is
  /// asked for again (re: #242).
  func completeDailyShow() async {
    let deletesBefore = journalDeletes
    do {
      let today = try await service.cardOfTheDay(now: now(), calendar: calendar)
      guard journalDeletes == deletesBefore else {
        await completeDailyShow()
        return
      }
      guard let card = today else {
        noteDaily(.invitation)
        return
      }

      show(card, quickly: false, deckUnchanged: false)
    } catch {
      noteDailyUnreadable()
    }
  }

  /// Sets what is known of today's card, which any read still running is too
  /// old to change.
  private func noteDaily(_ status: DailyStatus) {
    dailyReads += 1
    dailyStatus = status
  }

  /// The note of `card`, just read: the one saved since the read began, if
  /// one was.
  private func note(of card: DailyCard) -> String? {
    guard let id = card.entryID, let saved = notesSaved[id] else {
      return card.note
    }

    return saved
  }

  /// Shows `card`: turning over if this request drew it, face up at once if
  /// it was drawn before. One the journal could not save is on show and said
  /// not to be saved, and today still has no card: the invitation stays.
  ///
  /// A card drawn before is not shown by a cancelled task that could not have
  /// its art: what the wearer owns may not be known to one (docs/adr/0037),
  /// and the card would lie there without it. The next tap shows it.
  private func show(_ card: DailyCard, quickly: Bool, deckUnchanged: Bool) {
    noteDaily(card.saved ? .drawn(card.moonPhase) : .invitation)
    guard card.isNew || card.deck != nil || !Task.isCancelled else {
      return
    }

    let shown = ShownCard(
      detail: CardDetail(daily: card),
      resolved: nil,
      theme: card.deck?.theme,
      entryID: card.entryID,
      note: note(of: card),
    )
    guard card.isNew else {
      showAtOnce(shown)
      return
    }

    if deckUnchanged, let theme = card.deck?.theme {
      noteDeck(named: card.deckName, theme: theme)
    }
    reveal(shown, saved: card.saved, quickly: quickly)
  }
}
