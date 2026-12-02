/// Stands in for ReferenceFeature until the epic that builds it adds a real type. It gives
/// the module a source file, so the module and its test target compile and run.
public enum ReferenceFeatureModule {
  /// The module's name, as Package.swift declares it. Computed, so the module
  /// has a line its tests run and the coverage gate has something to measure.
  public static var name: String {
    "ReferenceFeature"
  }
}
