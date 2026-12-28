import StoreKit
import Testing

// MARK: - SigningCertificateTrait

/// Makes the test store's signing certificate exist before the first test.
///
/// The store signs with a certificate it makes once for each simulator, during
/// the first purchase there, and it dates that purchase a moment before the
/// certificate. A certificate's dates are whole seconds, so when a second
/// begins between the two, the purchase is signed before its certificate is
/// valid, and StoreKit rightly calls it unverified. Every later purchase is
/// dated after the certificate.
///
/// So the first purchase on a simulator is made here, once for each run, and
/// no test relies on it. Whether it verifies is left unasked, because that is
/// the accident described above; each test still asks it of its own purchases.
struct SigningCertificateTrait: SuiteTrait, TestScoping {
  // MARK: Internal

  func provideScope(
    for _: Test,
    testCase _: Test.Case?,
    performing function: @Sendable () async throws -> Void,
  ) async throws {
    try await makeCertificate()
    try await function()
  }

  // MARK: Private

  /// Buys the deck. The next `TestStore` clears the purchase.
  @MainActor
  private func makeCertificate() async throws {
    let result = try await TestStore().deck().purchase()
    guard case .success = result else {
      Issue.record("the purchase that makes the store's certificate answered \(result)")
      return
    }
  }
}

extension Trait where Self == SigningCertificateTrait {
  /// The test store's certificate exists before the suite's first test.
  static var signingCertificate: Self {
    Self()
  }
}
