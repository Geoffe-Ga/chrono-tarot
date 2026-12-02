// swift-tools-version: 6.2

// ChronoTarotKit holds everything but the app's entry point (docs/SPEC.md 9.1).
// Each target is one module of the table in docs/SPEC.md 9.2, and its
// dependencies are exactly that table's "May import" column:
//
// - Features never depend on each other; AppShell connects them (ARCH-1).
// - TarotCore depends on nothing, so its tests can run on Linux (ARCH-3).
//   Where SwiftUI cannot be imported (Linux), the manifest declares only the
//   Domain layer, so `swift test` builds nothing that needs SwiftUI, SwiftData
//   or StoreKit. CI's "Domain tests" job runs it that way
//   (scripts/test-package.sh). SwiftPM builds every declared test target into
//   one bundle, so `--filter` alone could not keep the other modules out.
// - No third-party packages (ARCH-4).
//
// swift-tools-version stays at 6.2, the oldest toolchain that builds the
// package (Xcode 26.3). Xcode 27 bundles Swift 6.4 and reads it too.

import PackageDescription

let features = ["DrawFeature", "ReferenceFeature", "JournalFeature", "DecksFeature"]

let modules: [(name: String, dependencies: [String])] = [
  ("TarotCore", []),
  ("DeckLibrary", ["TarotCore"]),
  ("Journal", ["TarotCore"]),
  ("DeckStore", ["TarotCore"]),
  ("DrawService", ["TarotCore", "DeckLibrary", "Journal"]),
  ("DesignSystem", []),
] + features.map { ($0, ["TarotCore", "DesignSystem"]) } + [
  ("AppShell", ["TarotCore", "DeckLibrary", "Journal", "DeckStore", "DrawService", "DesignSystem"] + features),
]

/// The strict compiler settings, given to every target, test targets included
/// (docs/SPEC.md 12.2). They match App/Config/Compiler.xcconfig: a local
/// package takes its settings from this manifest, not from the app's xcconfig.
/// The language mode is `swiftLanguageModes` below (QE-1).
let strict: [SwiftSetting] = [
  // QE-2: warnings are errors.
  .treatAllWarnings(as: .error),
  // QE-3: the stricter upcoming features, which Swift 6 mode does not turn on.
  .enableUpcomingFeature("ExistentialAny"),
  .enableUpcomingFeature("InternalImportsByDefault"),
  .enableUpcomingFeature("MemberImportVisibility"),
]

/// The modules that build with Foundation alone: the Domain layer (docs/SPEC.md 12.3).
let portable: Set = ["TarotCore"]

#if canImport(SwiftUI)
let declared = modules
let products: [Product] = [.library(name: "AppShell", targets: ["AppShell"])]
#else
let declared = modules.filter { portable.contains($0.name) }
let products: [Product] = []
#endif

let package = Package(
  name: "ChronoTarotKit",
  platforms: [
    .watchOS(.v26),
    // The host for `swift test`. No higher than the macOS that development
    // Macs run, or the test bundles cannot load.
    .macOS(.v15),
  ],
  products: products,
  targets: declared.flatMap { module in
    [
      .target(
        name: module.name,
        dependencies: module.dependencies.map { .target(name: $0) },
        swiftSettings: strict,
      ),
      .testTarget(
        name: "\(module.name)Tests",
        dependencies: [.target(name: module.name)],
        swiftSettings: strict,
      ),
    ]
  },
  swiftLanguageModes: [.v6],
)
