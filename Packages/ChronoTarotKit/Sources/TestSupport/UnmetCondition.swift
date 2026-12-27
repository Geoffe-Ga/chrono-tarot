/// What a test waited for that had not happened when its task was cancelled,
/// as a time limit cancels it.
public struct UnmetCondition: Error, Hashable, CustomStringConvertible {
  // MARK: Lifecycle

  /// The condition `what` names was not met.
  public init(_ what: String) {
    self.what = what
  }

  // MARK: Public

  /// What was waited for, to follow "until".
  public let what: String

  public var description: String {
    "cancelled while waiting until \(what)"
  }
}
