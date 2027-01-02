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

/// The service modules whose protocols a feature uses: the table's "service
/// protocols". Draw draws and saves through DrawService, the one
/// draw-then-save path, and Journal lists through Journal's `JournalStore`
/// protocol (docs/adr/0012). Draw reads quick reveal and the scroll hint, and
/// Decks shows the Settings screen, through Settings' `SettingsStore`
/// (docs/adr/0020). Reference browses the active deck through DeckLibrary's
/// read-only `DeckBrowsing`, which has no draw and no journal (docs/adr/0021),
/// and keeps the cards last viewed through Settings' `ListSettingsStore`
/// alone, never its switches (docs/adr/0022). Journal shows each entry's
/// thumbnail through DeckLibrary's read-only `DeckLookup`, which finds a deck
/// by id and has no draw and no active deck (docs/adr/0025). Decks lists the
/// catalog and chooses the active deck through DeckLibrary's `DeckChoosing`,
/// which has no draw and no journal (docs/adr/0030), and buys one through
/// DeckStore's `DeckSelling`, which does not say what is owned
/// (docs/adr/0035).
let services: [String: [String]] = [
  "DrawFeature": ["DrawService", "Settings"],
  "ReferenceFeature": ["DeckLibrary", "Settings"],
  "JournalFeature": ["Journal", "DeckLibrary"],
  "DecksFeature": ["Settings", "DeckLibrary", "DeckStore"],
]

/// The domain and service modules AppShell composes, besides the design
/// system and the features.
let shellServices = ["TarotCore", "DeckLibrary", "Journal", "DeckStore", "Settings", "DrawService"]

let modules: [(name: String, dependencies: [String])] = [
  ("TarotCore", []),
  // The library decides which deck is active from what the wearer chose
  // (Settings) and what they own (DeckStore), docs/adr/0030.
  ("DeckLibrary", ["TarotCore", "DeckStore", "Settings"]),
  ("Journal", ["TarotCore"]),
  ("DeckStore", ["TarotCore"]),
  ("Settings", []),
  ("DrawService", ["TarotCore", "DeckLibrary", "Journal", "Settings"]),
  ("DesignSystem", []),
] + features.map { ($0, ["TarotCore", "DesignSystem"] + services[$0, default: []]) } + [
  // AppShell reloads the widget and reads the link it carries, so both sides
  // share one kind and one URL (docs/adr/0033).
  ("AppShell", ["DesignSystem", "Widgets"] + shellServices + features),
  // The widget extension's timeline and views (docs/SPEC.md 7.6, FR-SYS-4).
  // The extension links this module alone, never AppShell, so it carries no
  // feature, no deck and no draw (docs/adr/0028). It reads the card of the
  // day from the journal, which it cannot write (docs/adr/0033).
  ("Widgets", ["TarotCore", "Journal", "DesignSystem"]),
  // Test doubles the test targets share: the seeded generator, a journal that
  // fails, and the fixture and counting deck sources (docs/SPEC.md 9.3). No product and no other module depends on
  // it, so it never reaches the app (RNG-1). Only the test targets in
  // `testSupported` link it (docs/adr/0012).
  ("TestSupport", ["TarotCore", "DeckStore", "Settings", "DeckLibrary", "Journal"]),
]

/// The modules whose test targets link TestSupport.
let testSupported: Set = [
  "DeckStore", "DeckLibrary", "DrawService", "DesignSystem", "DrawFeature", "ReferenceFeature", "JournalFeature",
  "DecksFeature",
  "AppShell", "Widgets",
]

/// The modules that ship resources. Each module with words to show or speak
/// (each feature, AppShell's intents, and the widget) has its own String
/// Catalog, read through `Bundle.module`, so its words live beside its code
/// (NFR-7, docs/adr/0019).
let sourceResources: [String: [Resource]] = [
  "DrawFeature": [.process("Localizable.xcstrings")],
  "ReferenceFeature": [.process("Localizable.xcstrings")],
  "JournalFeature": [.process("Localizable.xcstrings")],
  "DecksFeature": [.process("Localizable.xcstrings")],
  "AppShell": [.process("Localizable.xcstrings")],
  "Widgets": [.process("Localizable.xcstrings")],
]

/// The test targets that read fixture files through `Bundle.module`. TarotCore's
/// fixture deck packs are shared with the deck tool (docs/SPEC.md 8.4, TOOL-3).
/// Journal's are the stores each released schema wrote, which every later
/// schema must open (DATA-4, docs/journal-migrations.md).
let testResources: [String: [Resource]] = [
  "TarotCore": [.copy("Fixtures")],
  "Journal": [.copy("Fixtures")],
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
/// AppShell for the watch app, and Widgets for the widget extension.
let products: [Product] = [
  .library(name: "AppShell", targets: ["AppShell"]),
  .library(name: "Widgets", targets: ["Widgets"]),
]
#else
let declared = modules.filter { portable.contains($0.name) }
let products: [Product] = []
#endif

let package = Package(
  name: "ChronoTarotKit",
  // The language each module's String Catalog is written in (docs/adr/0019).
  defaultLocalization: "en",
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
        resources: sourceResources[module.name],
        swiftSettings: strict,
      ),
      .testTarget(
        name: "\(module.name)Tests",
        dependencies: [.target(name: module.name)]
          + (testSupported.contains(module.name) ? [.target(name: "TestSupport")] : []),
        resources: testResources[module.name],
        swiftSettings: strict,
      ),
    ]
  },
  swiftLanguageModes: [.v6],
)
