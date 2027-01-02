/// What a tap on a card's art does, and how VoiceOver reads that button.
struct ArtOpening {
  let label: String
  let open: @MainActor () -> Void
}
