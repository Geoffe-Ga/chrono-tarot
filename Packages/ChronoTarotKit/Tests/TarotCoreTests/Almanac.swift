@testable import TarotCore

// MARK: - Almanac

/// Phases of the moon from the US Naval Observatory, Astronomical
/// Applications Department, "Phases of the Moon" data service:
///
///     https://aa.usno.navy.mil/api/moon/phases/year?year=YYYY
///
/// fetched on 2026-12-12 for each year below. Times are UT, to the minute,
/// as the service gives them. Each run is five consecutive phases, so the
/// days between them can be checked too. The 2020 run holds the phase on
/// which a mean-synodic-month model is worst (19.3 hours off, first quarter
/// 2020-04-01), the reason this function corrects for the orbit.
enum Almanac {
  static let runs: [[AlmanacPhase]] = [
    [
      AlmanacPhase(1996, 3, 5, 9, 23, .fullMoon),
      AlmanacPhase(1996, 3, 12, 17, 15, .lastQuarter),
      AlmanacPhase(1996, 3, 19, 10, 45, .newMoon),
      AlmanacPhase(1996, 3, 27, 1, 31, .firstQuarter),
      AlmanacPhase(1996, 4, 4, 0, 7, .fullMoon),
    ],
    [
      AlmanacPhase(2001, 5, 23, 2, 46, .newMoon),
      AlmanacPhase(2001, 5, 29, 22, 9, .firstQuarter),
      AlmanacPhase(2001, 6, 6, 1, 39, .fullMoon),
      AlmanacPhase(2001, 6, 14, 3, 28, .lastQuarter),
      AlmanacPhase(2001, 6, 21, 11, 58, .newMoon),
    ],
    [
      AlmanacPhase(2008, 8, 8, 20, 20, .firstQuarter),
      AlmanacPhase(2008, 8, 16, 21, 16, .fullMoon),
      AlmanacPhase(2008, 8, 23, 23, 50, .lastQuarter),
      AlmanacPhase(2008, 8, 30, 19, 58, .newMoon),
      AlmanacPhase(2008, 9, 7, 14, 4, .firstQuarter),
    ],
    [
      AlmanacPhase(2015, 2, 3, 23, 9, .fullMoon),
      AlmanacPhase(2015, 2, 12, 3, 50, .lastQuarter),
      AlmanacPhase(2015, 2, 18, 23, 47, .newMoon),
      AlmanacPhase(2015, 2, 25, 17, 14, .firstQuarter),
      AlmanacPhase(2015, 3, 5, 18, 5, .fullMoon),
    ],
    [
      AlmanacPhase(2020, 3, 16, 9, 34, .lastQuarter),
      AlmanacPhase(2020, 3, 24, 9, 28, .newMoon),
      AlmanacPhase(2020, 4, 1, 10, 21, .firstQuarter),
      AlmanacPhase(2020, 4, 8, 2, 35, .fullMoon),
      AlmanacPhase(2020, 4, 14, 22, 56, .lastQuarter),
    ],
    [
      AlmanacPhase(2024, 1, 4, 3, 30, .lastQuarter),
      AlmanacPhase(2024, 1, 11, 11, 57, .newMoon),
      AlmanacPhase(2024, 1, 18, 3, 52, .firstQuarter),
      AlmanacPhase(2024, 1, 25, 17, 54, .fullMoon),
      AlmanacPhase(2024, 2, 2, 23, 18, .lastQuarter),
    ],
    [
      AlmanacPhase(2033, 6, 26, 21, 7, .newMoon),
      AlmanacPhase(2033, 7, 4, 17, 12, .firstQuarter),
      AlmanacPhase(2033, 7, 12, 9, 28, .fullMoon),
      AlmanacPhase(2033, 7, 19, 4, 7, .lastQuarter),
      AlmanacPhase(2033, 7, 26, 8, 12, .newMoon),
    ],
    [
      AlmanacPhase(2038, 12, 11, 17, 30, .fullMoon),
      AlmanacPhase(2038, 12, 19, 9, 29, .lastQuarter),
      AlmanacPhase(2038, 12, 26, 1, 2, .newMoon),
      AlmanacPhase(2039, 1, 2, 7, 37, .firstQuarter),
      AlmanacPhase(2039, 1, 10, 11, 45, .fullMoon),
    ],
  ]

  static let phases = runs.flatMap(\.self)

  /// Phases from the same USNO service that fall on a day when New York
  /// changes its clocks: a 25-hour day when it falls back (2013-11-03,
  /// 2023-11-05) and a 23-hour day when it springs forward (2024-03-10,
  /// 2017-03-12). Their New York local times are 07:50, 03:37 (after the
  /// change), 05:00 and 10:54.
  static let clockChangeDays: [AlmanacPhase] = [
    AlmanacPhase(2013, 11, 3, 12, 50, .newMoon),
    AlmanacPhase(2023, 11, 5, 8, 37, .lastQuarter),
    AlmanacPhase(2024, 3, 10, 9, 0, .newMoon),
    AlmanacPhase(2017, 3, 12, 14, 54, .fullMoon),
  ]

  /// Each pair of consecutive phases in a run.
  static let halfwayDays: [(AlmanacPhase, AlmanacPhase)] = runs.flatMap { run in
    Array(zip(run, run.dropFirst()))
  }
}
