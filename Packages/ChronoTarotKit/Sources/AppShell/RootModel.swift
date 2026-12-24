public import Observation
import Widgets

/// The app's root navigation state: which of the three areas is showing.
///
/// The app opens on Draw (docs/SPEC.md 6.1). The selection is a plain value the
/// paged `TabView` writes. The Journal reloads when it changes, and also when a
/// draw is saved (`CompositionRoot.journalReloadKey`), so nothing depends on
/// when it changes: watchOS 26 reports a swipe as it starts and watchOS 27 at
/// its halfway point, and the same code has to be correct on both.
@MainActor
@Observable
public final class RootModel {
  // MARK: Lifecycle

  /// Creates the model with Draw selected.
  public init() {
    // Every stored property starts at its declared value.
  }

  // MARK: Public

  /// The area on screen.
  public var selectedArea: Area = .draw

  /// How many links from a widget have been taken since launch. The root
  /// view keys the task that follows each on it (ARCH-8), so the same link
  /// tapped twice is followed twice.
  public private(set) var linksOpened = 0

  // MARK: Internal

  /// Takes `link`, in place of one not yet followed.
  func open(_ link: CardOfTheDayLink) {
    self.link = link
    linksOpened += 1
  }

  /// The link to follow, or `nil` for none. It is handed over once.
  func takeLink() -> CardOfTheDayLink? {
    defer { link = nil }
    return link
  }

  // MARK: Private

  /// The link taken and not yet followed.
  @ObservationIgnored private var link: CardOfTheDayLink?
}
