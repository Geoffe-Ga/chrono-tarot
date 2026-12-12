import DeckLibrary
import Foundation
import TarotCore
import TestSupport
@testable import ReferenceFeature

/// Reference models over the shared fixture packs.
@MainActor
enum ReferenceModels {
  /// A model over the fixture deck, read through a real library.
  static func fixture() throws -> ReferenceModel {
    try ReferenceModel(library: DeckLibrary(source: FixtureDeckSource.fixtures("fixture-deck")))
  }

  /// A model over the fixture deck, loaded.
  static func loaded() async throws -> ReferenceModel {
    let model = try fixture()
    await model.load()
    return model
  }
}
