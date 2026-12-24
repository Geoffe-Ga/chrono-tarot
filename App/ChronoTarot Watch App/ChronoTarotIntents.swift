import AppIntents
import AppShell

/// The App Intents the watch app offers, all of them in ChronoTarotKit's
/// AppShell module (docs/SPEC.md 7.6). Naming the package here is how the
/// system finds intents that live in a linked library.
struct ChronoTarotIntents: AppIntentsPackage {
  static var includedPackages: [any AppIntentsPackage.Type] {
    [AppShellIntents.self]
  }
}
