/// The five things ``StoreKitEntitlementProvider`` asks of the App Store
/// (docs/adr/0037).
///
/// It decides nothing. The rules are the provider's, so `swift test` checks
/// them over a scripted storefront: StoreKit answers nothing without an app
/// on a watch. AppShell's `StoreKitStorefront` is the one that calls
/// StoreKit.
public protocol DeckStorefront: Sendable {
  /// What the product costs, as the store writes it for this wearer, or `nil`
  /// if the store does not have it.
  ///
  /// - Throws: Why the store could not be asked.
  func price(ofProduct id: String) async throws -> String?

  /// Asks the wearer to buy the product, and answers once they have decided.
  ///
  /// - Throws: Why it could not be bought.
  func purchase(productID: String) async throws -> StorefrontAnswer

  /// Has the store fetch the wearer's purchases again, which may ask for their
  /// password. It says nothing of what it found.
  ///
  /// - Throws: Why it could not.
  func sync() async throws

  /// Every purchase the wearer has now. Asked in a cancelled task, StoreKit
  /// answers with none, or with only some of them, and does not say so.
  func entitlements() async -> [StoreTransaction]

  /// Hands `handle` each transaction that arrives from outside a call of
  /// ``purchase(productID:)``, for as long as the calling task runs: first
  /// any left unfinished, by an earlier launch or by this one, and then an
  /// approval, a purchase on another device or a refund as it comes. One may
  /// be handed over twice.
  func followUpdates(_ handle: @escaping @Sendable (StoreTransaction) async -> Void) async
}
