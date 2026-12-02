// swift-tools-version: 6.2

// ChronoTarotKit holds everything but the app's entry point (docs/SPEC.md 9.1).
// Each target is one module of the table in docs/SPEC.md 9.2, and its
// dependencies are exactly that table's "May import" column:
//
// - Features never depend on each other; AppShell connects them (ARCH-1).
// - TarotCore depends on nothing, so its tests can run on Linux (ARCH-3).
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

let package = Package(
  name: "ChronoTarotKit",
  platforms: [
    .watchOS(.v26),
    // The host for `swift test`. No higher than the macOS that development
    // Macs run, or the test bundles cannot load.
    .macOS(.v15),
  ],
  products: [
    .library(name: "AppShell", targets: ["AppShell"]),
  ],
  targets: modules.flatMap { module in
    [
      .target(
        name: module.name,
        dependencies: module.dependencies.map { .target(name: $0) },
      ),
      .testTarget(
        name: "\(module.name)Tests",
        dependencies: [.target(name: module.name)],
      ),
    ]
  },
  swiftLanguageModes: [.v6],
)
