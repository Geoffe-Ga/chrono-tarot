/// Where in a draw a refund lands.
enum RefundMoment: CaseIterable {
  /// As the library is told what is owned, which it asks once it knows which
  /// deck was chosen.
  case ownershipRead

  /// As the draw reads whether reversals are on, once it has its deck.
  case reversalsRead
}
