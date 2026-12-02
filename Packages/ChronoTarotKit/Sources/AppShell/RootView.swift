public import SwiftUI

/// The app's root: the three areas as pages, side by side, opening on Draw.
///
/// Each page is a placeholder until the epic that builds its area replaces it.
public struct RootView: View {
  // MARK: Lifecycle

  /// Creates the root view over the model that holds its selection.
  public init(model: RootModel) {
    self.model = model
  }

  // MARK: Public

  public var body: some View {
    TabView(selection: $model.selectedArea) {
      ForEach(Area.allCases, id: \.self) { area in
        Text(area.title)
          .font(.headline)
          .tag(area)
      }
    }
    // Paged style exists on watchOS but not on macOS, where `swift test` runs.
    #if os(watchOS)
    .tabViewStyle(.page)
    #endif
  }

  // MARK: Private

  @Bindable private var model: RootModel
}

#Preview {
  RootView(model: RootModel())
}
