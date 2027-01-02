/// A card's art open at the full width of the screen, over its detail.
public extension ReferenceModel {
  /// Whether any card's art is open.
  var isArtOpen: Bool {
    artOpenOn != nil
  }

  /// Whether the art on the page `route` is open. It opens only on the page
  /// on screen, and only that page closes it. Opening it is no view of a card: it
  /// records none.
  ///
  /// The page's sheet binds `$model[isArtOpenOn: route]`, a key-path binding of
  /// the same identity on every redraw.
  internal subscript(isArtOpenOn route: ReferenceRoute) -> Bool {
    get { artOpenOn == route }
    set {
      if newValue, path.last == route {
        artOpenOn = route
      } else if !newValue, artOpenOn == route {
        artOpenOn = nil
      }
    }
  }
}
