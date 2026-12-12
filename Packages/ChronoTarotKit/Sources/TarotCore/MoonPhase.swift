public import Foundation

/// One of the eight phases of the moon, for the moon-phase stamp on a card of
/// the day (FR-DAY-4, FR-DAY-5, ADR-0002).
///
/// The raw value is a stable identifier, never shown: a feature module turns
/// it into words from its own String Catalog (ADR-0019).
public enum MoonPhase: String, CaseIterable, Sendable {
  /// The moon between the earth and the sun, unlit.
  case newMoon

  /// Less than half lit, and growing.
  case waxingCrescent

  /// Half lit, a quarter of the way round from new.
  case firstQuarter

  /// More than half lit, and growing.
  case waxingGibbous

  /// The earth between the moon and the sun, fully lit.
  case fullMoon

  /// More than half lit, and shrinking.
  case waningGibbous

  /// Half lit, three quarters of the way round from new.
  case lastQuarter

  /// Less than half lit, and shrinking.
  case waningCrescent

  // MARK: Public

  /// The SF Symbol that draws this phase.
  public var symbolName: String {
    switch self {
    case .newMoon: "moonphase.new.moon"
    case .waxingCrescent: "moonphase.waxing.crescent"
    case .firstQuarter: "moonphase.first.quarter"
    case .waxingGibbous: "moonphase.waxing.gibbous"
    case .fullMoon: "moonphase.full.moon"
    case .waningGibbous: "moonphase.waning.gibbous"
    case .lastQuarter: "moonphase.last.quarter"
    case .waningCrescent: "moonphase.waning.crescent"
    }
  }

  /// The moon's phase on the day that holds `date`, in `calendar`'s time zone.
  ///
  /// A new moon, quarter or full moon is an instant. It names the one local
  /// day whose span, from midnight up to but not including the next
  /// midnight, holds that instant; every other day takes the crescent or
  /// gibbous phase between. The instant agrees with the US Naval
  /// Observatory's to within about an hour from 1995 to 2045, so the day
  /// agrees with the almanac's to within one.
  public static func on(_ date: Date, in calendar: Calendar) -> MoonPhase {
    let start = calendar.startOfDay(for: date)
    // A day is 23 to 25 hours long, so 36 hours on is always the next day.
    let end = calendar.startOfDay(for: start.addingTimeInterval(36 * 3600))
    let startAngle = elongation(at: start)
    var endAngle = elongation(at: end)
    if endAngle < startAngle {
      endAngle += 360
    }
    // The quarters at or past each end: the day holds one if they differ,
    // because the moon gains about 12 degrees a day, never 90.
    let quarterAtStart = Int((startAngle / 90).rounded(.up))
    let quarterAtEnd = Int((endAngle / 90).rounded(.up))
    if quarterAtEnd > quarterAtStart {
      return principal[quarterAtStart % 4]
    }
    return allCases[(2 * quarterAtStart + 7) % 8]
  }

  // MARK: Internal

  /// The phases that are instants, a quarter turn apart.
  static let principal: [MoonPhase] = [.newMoon, .firstQuarter, .fullMoon, .lastQuarter]

  /// The moon's elongation from the sun in ecliptic longitude at `date`, in
  /// degrees from 0 up to 360: 0 at new moon, 90 at first quarter, 180 at
  /// full moon and 270 at last quarter.
  ///
  /// The mean elongation and the mean anomalies are Meeus, *Astronomical
  /// Algorithms*, 2nd ed., eq. 47.2 to 47.4. Three periodic terms correct
  /// it: the moon's equation of the centre (6.289 sin M′), the sun's with
  /// the moon's annual equation (−1.915 − 0.186 = −2.100 sin M), and the
  /// evection (1.274 sin(2D − M′)), all from Meeus table 47.A and ch. 25.
  /// The next largest term, the variation (0.658 sin 2D), is left out
  /// because it is zero at every quarter, where 2D is a multiple of 180
  /// degrees, so it hardly moves a phase's instant.
  /// The mean model alone is up to 19 hours off the almanac; with these
  /// terms the worst is 1.1 hours. Time is taken as UTC, not TT: the
  /// minute between them moves the moon by under a hundredth of a degree.
  static func elongation(at date: Date) -> Double {
    let centuries = date.timeIntervalSince(j2000) / (36525 * 86400)
    let meanElongation = 297.8501921 + 445_267.1114034 * centuries
    let sunAnomaly = radians(357.5291092 + 35999.0502909 * centuries)
    let moonAnomaly = radians(134.9633964 + 477_198.8675055 * centuries)
    let angle = meanElongation
      + 6.289 * sin(moonAnomaly)
      - 2.100 * sin(sunAnomaly)
      + 1.274 * sin(2 * radians(meanElongation) - moonAnomaly)
    let turn = angle.truncatingRemainder(dividingBy: 360)
    return turn < 0 ? turn + 360 : turn
  }

  // MARK: Private

  /// J2000.0, 2000-01-01 12:00 UTC: 365.5 days before the reference date.
  private static let j2000 = Date(timeIntervalSinceReferenceDate: -365.5 * 86400)

  private static func radians(_ degrees: Double) -> Double {
    degrees * .pi / 180
  }
}
