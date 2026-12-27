// MARK: - ResolvedCard

/// One card of a deck, with the base text layered under the deck's overrides.
public struct ResolvedCard: Hashable, Sendable {
  /// The position the card fills.
  public let position: CardPosition

  /// The deck's title for the card, or `.untitled` if it prints none.
  public let title: CardTitle

  /// The base text's title for the position, such as "Death", whatever the
  /// deck's override says: a deck that prints the card untitled, or under
  /// a title of its own, still leaves the position its name (docs/SPEC.md
  /// 8.5). It is what VoiceOver reads for an untitled card (``spokenName``).
  public let positionName: String

  /// The printed numeral, such as "XI"; `nil` if the card has none.
  ///
  /// By default the Major Arcana carry Roman numerals, with "0" for the Fool,
  /// and minor cards carry none.
  public let numeral: String?

  /// The card's place in its group's running order. By default it is the
  /// position's number.
  public let order: Int

  /// The upright meaning and keywords.
  public let upright: CardMeaning

  /// The reversed meaning and keywords.
  public let reversed: CardMeaning

  /// The one-line summary for small surfaces.
  public let summary: String

  /// The name the card goes by: its title, or, for a card the deck prints
  /// untitled, its numeral, or failing that its position.
  public var name: String {
    switch title {
    case let .titled(title): title
    case .untitled: numeral ?? position.rawValue
    }
  }

  /// The name VoiceOver reads for the card: its title, or, for a card the
  /// deck prints untitled, its position's name, never the numeral it shows
  /// (docs/SPEC.md 8.5). Every surface that names a card to VoiceOver reads
  /// this, while ``name`` stays what the wearer sees.
  public var spokenName: String {
    switch title {
    case let .titled(title): title
    case .untitled: positionName
    }
  }
}

extension ResolvedCard {
  /// Layers a deck's override, if it has one, over the base entry.
  init(position: CardPosition, base: BaseEntry, override: CardOverride?) {
    let layer = override ?? .inheritAll
    self.init(
      position: position,
      title: layer.title.resolve(base.title).map(CardTitle.titled) ?? .untitled,
      positionName: base.title,
      numeral: layer.numeral.resolve(StandardOrder.numeral(of: position)),
      order: layer.order.resolve(position.number),
      upright: CardMeaning(
        text: layer.upright.resolve(base.upright),
        keywords: layer.uprightKeywords.resolve(base.uprightKeywords),
      ),
      reversed: CardMeaning(
        text: layer.reversed.resolve(base.reversed),
        keywords: layer.reversedKeywords.resolve(base.reversedKeywords),
      ),
      summary: layer.summary.resolve(base.summary),
    )
  }

  /// The meaning in one orientation.
  public func meaning(_ orientation: Orientation) -> CardMeaning {
    orientation == .upright ? upright : reversed
  }
}
