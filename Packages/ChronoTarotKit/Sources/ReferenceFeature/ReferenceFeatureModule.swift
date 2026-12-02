/// Stands in for ReferenceFeature until the epic that builds it adds a real type. It gives
/// the module a source file, so the module and its test target compile and run.
public enum ReferenceFeatureModule {
  /// The module's name, as Package.swift declares it.
  public static let name = "ReferenceFeature"
}
