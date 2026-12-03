/// Any key of a JSON object, so a decoder can list the keys it was given and
/// reject the ones the contract does not define.
struct JSONKey: CodingKey {
  // MARK: Lifecycle

  init(_ name: String) {
    self.stringValue = name
  }

  init?(stringValue: String) {
    self.init(stringValue)
  }

  /// JSON objects are keyed by text only.
  init?(intValue _: Int) {
    nil
  }

  // MARK: Internal

  let stringValue: String

  let intValue: Int? = nil
}
