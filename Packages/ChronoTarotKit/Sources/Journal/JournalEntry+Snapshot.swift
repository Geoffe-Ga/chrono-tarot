public import Foundation
public import TarotCore

/// What a saved entry says about itself, read alike by Draw's service and
/// the Journal area.
public extension JournalEntry {
  /// The zone the entry was drawn in, or `calendar`'s own if this version
  /// does not know the zone it recorded.
  func drawnZone(orIn calendar: Calendar) -> TimeZone {
    TimeZone(identifier: timeZoneID) ?? calendar.timeZone
  }

  /// The moon's phase on the day the card was drawn, where it was drawn, for
  /// the stamp on a card of the day; `nil` for an ordinary draw, which
  /// carries no stamp (FR-DAY-4). It is worked out from the entry's date and
  /// never stored (ADR-0002).
  func moonPhase(in calendar: Calendar) -> MoonPhase? {
    guard kind == .daily else {
      return nil
    }

    var there = calendar
    there.timeZone = drawnZone(orIn: calendar)
    return MoonPhase.on(drawnAt, in: there)
  }

  /// When this entry, a card of the day, is today's card, for a wearer in
  /// `calendar`'s zone (FR-DAY-2, docs/adr/0032).
  func dailyPeriod(in calendar: Calendar) -> DailyCardPeriod {
    DailyCardPeriod(drawnAt: drawnAt, in: drawnZone(orIn: calendar), readIn: calendar.timeZone)
  }

  /// The card's name as VoiceOver reads it, given the entry's `deck`: the
  /// deck's spoken name for the card when the entry saved the name the deck
  /// shows for it now, so an untitled card saved as its numeral is read by
  /// its position's name (docs/SPEC.md 8.5); otherwise the name the entry
  /// saved, as it was when drawn (FR-JRN-10).
  func spokenTitle(in deck: ResolvedDeck) -> String {
    let card = deck.card(position)
    return card.name == cardTitle ? card.spokenName : cardTitle
  }
}

public extension [JournalEntry] {
  /// Today's card at `now`, for a wearer in `calendar`'s zone, among these
  /// entries, which are oldest first; `nil` if none is (FR-DAY-1,
  /// docs/adr/0032). Draw's service and the widget both choose with it.
  ///
  /// It is the newest, because after a flight west two dates' cards can both
  /// be today's, and the newest is the one the wearer last saw.
  func cardOfTheDay(at now: Date, in calendar: Calendar) -> JournalEntry? {
    last { $0.kind == .daily && $0.dailyPeriod(in: calendar).contains(now) }
  }
}
