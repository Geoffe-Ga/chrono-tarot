public import DeckLibrary
import Foundation
public import Observation
import os

/// About's state (FR-SET-1): the app's version, whether the screen is open,
/// and the attribution of every deck in the app (REL-6).
@MainActor
@Observable
public final class AboutModel {
  // MARK: Lifecycle

  /// A model that credits the decks of `library`, for an app of version
  /// `version`, or `nil` if it is not known. Nothing is read until ``load()``.
  public init(version: String?, library: any DeckCrediting) {
    self.version = version
    self.library = library
  }

  // MARK: Public

  /// The app's version, such as 1.0, or `nil` if it is not known.
  public let version: String?

  /// Whether About covers the Settings list (ARCH-11). The navigation
  /// stack's binding writes it when the wearer goes back.
  public var isOpen = false

  /// Whose art the decks carry, as far as it has been read.
  public private(set) var credits = DeckCredits.loading

  /// The line that names the app's version, or `nil` if it is not known. A
  /// version is not a number, so it is shown as written in every locale.
  public var versionLine: String? {
    version.map { String(format: SettingsCopy.aboutVersion.string, $0) }
  }

  /// The wearer taps About.
  public func open() {
    isOpen = true
  }

  /// Settings opens on its list, whatever covered it when it was closed.
  public func openOnList() {
    isOpen = false
  }

  /// Reads the attributions. About's task runs it each time the screen
  /// appears, so opening it again after a failure asks again. Once read they
  /// stand: the packs do not change while the app runs. A read that failed
  /// because its task was cancelled, as when About closes, is not a failure
  /// to show.
  public func load() async {
    do {
      credits = try await .ready(library.attributions())
    } catch {
      guard !Task.isCancelled else {
        return
      }

      Self.logger.error("The attributions could not be read: \(String(describing: error), privacy: .public)")
      if credits == .loading {
        credits = .failed
      }
    }
  }

  // MARK: Private

  private static let logger = Logger(subsystem: "com.creekmasons.ChronoTarot", category: "DecksFeature")

  private let library: any DeckCrediting
}
