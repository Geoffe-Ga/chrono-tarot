public import AppIntents
import Foundation

/// What the draw control opens: Draw, and nothing else. `OpenIntent` asks
/// for a target, and this is the only one, so the control never needs the
/// wearer to choose.
public enum DrawControlTarget: String, AppEnum {
  /// The Draw area.
  case draw

  // MARK: Public

  /// What the system calls the kind of target.
  public static let typeDisplayRepresentation = TypeDisplayRepresentation(
    name: LocalizedStringResource(
      "control.draw.target",
      defaultValue: "Area",
      bundle: WidgetCopy.bundleDescription,
    ),
  )

  /// What the system calls each target.
  public static let caseDisplayRepresentations: [Self: DisplayRepresentation] = [
    .draw: DisplayRepresentation(
      title: LocalizedStringResource(
        "control.draw.target.draw",
        defaultValue: "Draw",
        bundle: WidgetCopy.bundleDescription,
      ),
    ),
  ]
}
