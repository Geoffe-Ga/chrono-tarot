#if DEBUG
/// Entitlements a test, or a Debug build, decides: the wearer owns exactly
/// the decks it is given, until ``setOwned(_:)`` changes them (IAP-11).
///
/// The whole file is compiled out of Release, so Release code that named it
/// would not build, and scripts/ci/archive_guard.py fails a Release archive
/// whose watch app holds this type's name (docs/adr/0030). Nothing a wearer
/// can do in a shipped app reaches it.
public actor FakeEntitlementProvider: EntitlementProvider {
  // MARK: Lifecycle

  /// A provider whose wearer owns `owned`.
  public init(owned: Set<String> = []) {
    self.owned = owned
  }

  // MARK: Public

  /// How many streams ``changes()`` has made, so a test can wait until the
  /// app listens before it changes anything.
  public var listenerCount: Int {
    listeners.count
  }

  public func ownedDecks() -> Set<String> {
    owned
  }

  /// A stream of the changes ``setOwned(_:)`` makes from now on. Changes
  /// nobody has heard yet are heard as one.
  public func changes() -> AsyncStream<Void> {
    let (stream, continuation) = AsyncStream.makeStream(of: Void.self, bufferingPolicy: .bufferingNewest(1))
    listeners.append(continuation)
    return stream
  }

  /// Changes the decks the wearer owns to `decks`, as a purchase, a restore
  /// or a refund would, and tells every listener.
  public func setOwned(_ decks: Set<String>) {
    owned = decks
    for listener in listeners {
      listener.yield()
    }
  }

  /// Ends every stream, as a provider with nothing more to say would.
  public func finish() {
    for listener in listeners {
      listener.finish()
    }
    listeners = []
  }

  // MARK: Private

  private var owned: Set<String>
  private var listeners: [AsyncStream<Void>.Continuation] = []
}
#endif
