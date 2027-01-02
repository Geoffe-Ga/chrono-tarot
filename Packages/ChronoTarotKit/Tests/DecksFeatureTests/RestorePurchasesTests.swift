import DeckLibrary
import DeckStore
import Settings
import Testing
import TestSupport
@testable import DecksFeature

/// Restore Purchases in Settings and on a deck's page (IAP-5): what each
/// ending says and plays, and that it runs once, and only for a tap.
@MainActor
@Suite(.timeLimit(.minutes(5)))
struct RestorePurchasesTests {
  // MARK: Internal

  @Test(arguments: [
    (RestoreOutcome.restored, SettingsCopy.restoreDone),
    (.nothingFound, .restoreNothing),
    (.cancelled, .restoreFailed),
    (.failed, .restoreFailed),
    (.offline, .restoreOffline),
    (.unverified, .restoreUnverified),
  ])
  func `each ending says so in words, aloud too, and plays no more than it should`(
    outcome: RestoreOutcome,
    copy: SettingsCopy,
  ) async {
    let announcements = RestoreAnnouncements()
    let store = FakeEntitlementProvider(restoreOutcome: outcome)
    let model = await Self.listed(store) { announcements.heard.append($0) }
    model.requestRestore()
    #expect(model.isRestoring)
    #expect(model.restoresAsked == 1, "the view's task is keyed on it")
    await model.completeRestore()
    #expect(!model.isRestoring)
    #expect(model.restoreOutcome?.copy == copy)
    #expect(model.restoresMade == (outcome == .restored ? 1 : 0))
    let failures: Set = [RestoreOutcome.failed, .offline, .unverified]
    #expect(model.restoreFailures == (failures.contains(outcome) ? 1 : 0))
    #expect(announcements.heard.map(\.outcome) == [outcome])
  }

  @Test
  func `a deck restored from its own page is offered for use there, and not made active`() async {
    let store = FakeEntitlementProvider(prices: [Self.premium: Self.price], restorable: [Self.premium])
    let model = await Self.opened(store)
    model.requestRestore()
    await model.completeRestore()
    #expect(Self.offer(of: model) == .owned)
    #expect(model.activeDeckID == "development")
  }

  /// The password prompt comes only for a tap (IAP-5).
  @Test
  func `nothing is restored unless it is asked for`() async {
    let store = FakeEntitlementProvider(prices: [Self.premium: Self.price])
    let model = await Self.opened(store)
    await model.completeRestore()
    model.openOnList()
    await model.load()
    await model.completeRestore()
    #expect(await store.restoreCount == 0)
    // Settings closed between the tap and the task, and is opened again.
    model.requestRestore()
    model.openOnList()
    await model.completeRestore()
    #expect(await store.restoreCount == 0)
    #expect(model.canRestore)
    // Nothing is left for the next opening, whatever it starts first.
    model.requestRestore()
    model.dropUnbegunRequests()
    await model.completeRestore()
    #expect(await store.restoreCount == 0)
    #expect(model.canRestore)
  }

  @Test
  func `while it runs a second restore and a purchase are ignored, and Settings closing and opening changes neither`(
  ) async {
    let store = FakeEntitlementProvider(prices: [Self.premium: Self.price])
    let probe = DeckPageProbe()
    let hooked = HookedDeckStore(store: store, whileRestoring: {
      // Once: were a second to start, it must fail this test, not go on.
      guard probe.offers.isEmpty else {
        return
      }

      probe.offers.append(Self.offer(of: probe.model))
      probe.model?.requestRestore()
      await probe.model?.completeRestore()
      probe.model?.requestPurchase()
      probe.model?.dropUnbegunRequests()
      probe.model?.openOnList()
      #expect(probe.model?.canRestore == false)
    })
    let model = await Self.opened(store, selling: hooked)
    probe.model = model
    model.requestRestore()
    await model.completeRestore()
    #expect(probe.offers == [.forSale(price: Self.price)])
    #expect(await store.restoreCount == 1)
    #expect(model.restoresAsked == 1)
    #expect(model.purchasesAsked == 0)
    #expect(model.canRestore)
  }

  @Test
  func `during a purchase nothing can be restored`() async {
    let store = FakeEntitlementProvider(prices: [Self.premium: Self.price])
    let model = await Self.opened(store)
    model.requestPurchase()
    #expect(!model.canRestore)
    model.requestRestore()
    #expect(model.restoresAsked == 0)
    await model.completePurchase()
    #expect(model.canRestore)
  }

  @Test
  func `a deck waiting for approval can be restored, and then waits no more`() async {
    let store = FakeEntitlementProvider(
      prices: [Self.premium: Self.price],
      outcome: .pending,
      restorable: [Self.premium],
    )
    let model = await Self.opened(store)
    model.requestPurchase()
    await model.completePurchase()
    #expect(Self.offer(of: model) == .waitingForApproval)
    model.requestRestore()
    await model.completeRestore()
    #expect(Self.offer(of: model) == .owned)
  }

  @Test
  func `how it ended is said until the next restore, purchase or page, and a purchase's problem until a restore`(
  ) async {
    let store = FakeEntitlementProvider(prices: [Self.premium: Self.price], outcome: .failed)
    let model = await Self.opened(store)
    model.requestPurchase()
    await model.completePurchase()
    #expect(model.purchaseProblem == .failed)
    await Self.restore(model)
    #expect(model.purchaseProblem == nil)
    #expect(model.restoreOutcome == .nothingFound)
    model.requestRestore()
    #expect(model.restoreOutcome == nil)
    await model.completeRestore()
    model.requestPurchase()
    #expect(model.restoreOutcome == nil)
    await model.completePurchase()
    await Self.restore(model)
    model.openedDeckID = nil
    #expect(model.restoreOutcome == nil)
    await Self.restore(model)
    model.openOnList()
    #expect(model.restoreOutcome == nil)
  }

  /// Nobody is there to read it, and the task's own answers are old ones.
  @Test
  func `a restore whose Settings has closed says and plays nothing, and can be asked for again`() async throws {
    let announcements = RestoreAnnouncements()
    let gate = Gate()
    let store = FakeEntitlementProvider(restoreOutcome: .failed)
    let hooked = HookedDeckStore(store: store, whileRestoring: { await gate.hold(pastCancellation: true) })
    let model = await Self.listed(store, selling: hooked) { announcements.heard.append($0) }
    model.requestRestore()
    let restoring = Call { await model.completeRestore() }
    try await waitUntil("the restore is under way") { gate.isHeld }
    restoring.cancel()
    await store.setOwned([Self.premium])
    gate.open()
    try await restoring.value("the restore ends")
    #expect(model.ownedDeckIDs == ["development"], "AppShell's own task reads the list, not this one")
    #expect(model.restoreOutcome == nil)
    #expect(model.restoreFailures == 0)
    #expect(announcements.heard.isEmpty)
    #expect(model.canRestore)
  }

  /// Nothing above reaches the wrist otherwise.
  @Test
  func `the Settings screen runs it and plays both`() throws {
    let lines = try Repository.sourceLines("Packages/ChronoTarotKit/Sources/DecksFeature/SettingsView.swift")
    #expect(lines.contains(".task(id: decks.restoresAsked) { await decks.completeRestore() }"))
    #expect(lines.contains(".sensoryFeedback(Haptics.saved, trigger: decks.restoresMade)"))
    #expect(lines.contains(".sensoryFeedback(Haptics.failed, trigger: decks.restoreFailures)"))
  }

  // MARK: Private

  private static let premium = "premium-test"
  private static let price = "2,99 €"

  private static func restore(_ model: DecksModel) async {
    model.requestRestore()
    await model.completeRestore()
  }

  private static func listed(
    _ entitlements: FakeEntitlementProvider,
    selling store: (any DeckSelling)? = nil,
    announce: @escaping @MainActor (RestoreAnnouncement) -> Void = { _ in
      // Not what the test is about.
    },
  ) async -> DecksModel {
    let library = DeckLibrary(
      source: BundleDeckSource(roots: [Repository.developmentDecks]),
      choices: InMemorySettingsStore(),
      entitlements: entitlements,
    )
    let model = DecksModel(library: library, store: store ?? entitlements, announce: announce)
    await model.load()
    return model
  }

  /// A model with the premium deck's page open and read.
  private static func opened(
    _ entitlements: FakeEntitlementProvider,
    selling store: (any DeckSelling)? = nil,
  ) async -> DecksModel {
    let model = await listed(entitlements, selling: store)
    model.open(premium)
    await model.loadPage()
    return model
  }

  private static func offer(of model: DecksModel?) -> DeckOffer? {
    guard case let .ready(_, offer) = model?.page else {
      return nil
    }

    return offer
  }
}
