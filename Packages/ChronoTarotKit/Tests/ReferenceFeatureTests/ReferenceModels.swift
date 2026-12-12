import DeckLibrary
import Settings
import TestSupport
@testable import ReferenceFeature

/// Reference models over the shared fixture packs.
@MainActor
enum ReferenceModels {
  /// A model over the fixture deck, read through a real library, keeping its
  /// recently viewed cards in `recents`.
  static func fixture(recents: any ListSettingsStore = InMemorySettingsStore()) throws -> ReferenceModel {
    try ReferenceModel(library: DeckLibrary(source: FixtureDeckSource.fixtures("fixture-deck")), recents: recents)
  }

  /// A model over the fixture deck, loaded.
  static func loaded(recents: any ListSettingsStore = InMemorySettingsStore()) async throws -> ReferenceModel {
    let model = try fixture(recents: recents)
    await model.load()
    return model
  }
}
