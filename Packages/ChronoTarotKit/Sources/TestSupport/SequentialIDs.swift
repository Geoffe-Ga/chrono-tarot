public import Foundation
import Synchronization

/// Journal entry ids for tests, numbered from 1 in the order they are asked
/// for, so a test can say which id each entry gets (docs/SPEC.md 8.6, 9.3).
///
/// The app asks the system for each id; tests inject this instead, as they
/// inject the clock and the generator, and never read a random id.
public final class SequentialIDs: Sendable {
  // MARK: Lifecycle

  /// Creates a factory whose first id is `id(1)`.
  public init() {
    // Every stored property starts at its declared value.
  }

  // MARK: Public

  /// The id numbered `number`: zero but for its last eight bytes, which hold
  /// `number`.
  public static func id(_ number: UInt64) -> UUID {
    let bytes = withUnsafeBytes(of: number.bigEndian) { Array($0) }
    return UUID(uuid: (
      0, 0, 0, 0, 0, 0, 0, 0,
      bytes[0], bytes[1], bytes[2], bytes[3], bytes[4], bytes[5], bytes[6], bytes[7],
    ))
  }

  /// The next id: `id(1)`, then `id(2)`, and so on.
  public func next() -> UUID {
    let number = issued.withLock { issued in
      issued += 1
      return issued
    }
    return Self.id(number)
  }

  // MARK: Private

  private let issued = Mutex<UInt64>(0)
}
