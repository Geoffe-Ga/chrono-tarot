public import SwiftUI
import TarotCore

/// The Reference area: the deck's groups and a search over its cards, a
/// group's cards, and a card's detail, on one navigation stack bound to the
/// model's path (ARCH-11).
///
/// The view does not load by itself. AppShell asks the model to load while
/// Reference is the page on screen, so the deck is never read for a page the
/// wearer has not opened. The page carries the identifier `reference.page`
/// in every state, so a UI test can tell it has reached Reference.
public struct ReferenceView: View {
  // MARK: Lifecycle

  /// Creates the view over its model.
  public init(model: ReferenceModel) {
    self.model = model
  }

  // MARK: Public

  public var body: some View {
    NavigationStack(path: $model.path) {
      groupsPage
        .navigationTitle(ReferenceCopy.title.text)
        .navigationDestination(for: ReferenceRoute.self) { destination(for: $0) }
    }
    .accessibilityElement(children: .contain)
    .accessibilityIdentifier("reference.page")
  }

  // MARK: Internal

  /// The first page: the groups once the deck is read, and until then what
  /// is happening to it.
  @ViewBuilder
  var groupsPage: some View {
    switch model.status {
    case .loading:
      ReferenceLoadingView()

    case .failed:
      ReferenceFailedView(retry: model.requestRetry)

    case .ready:
      readyPage
        .searchable(text: $model.query, prompt: ReferenceCopy.searchPrompt.text)
    }
  }

  /// The first page once the deck is read: the groups, or while the wearer
  /// searches, the cards the search finds (FR-REF-5).
  @ViewBuilder
  var readyPage: some View {
    if model.isSearching {
      ReferenceSearchResults(results: model.results) { model.open($0) }
    } else {
      ReferenceGroupList(groups: model.groups) { model.open($0) }
    }
  }

  /// The page a route pushes.
  @ViewBuilder
  func destination(for route: ReferenceRoute) -> some View {
    switch route {
    case let .group(group):
      ReferenceCardList(rows: model.rows(in: group)) { model.open($0) }
        .navigationTitle(Text(verbatim: model.groupName(group) ?? ""))

    case let .card(position):
      if let detail = detailView(for: position) {
        detail
      }
    }
  }

  /// The detail page for the card at `position`, whose Flip turns the
  /// model's card, or `nil` until the deck is read.
  func detailView(for position: CardPosition) -> ReferenceCardDetailView? {
    model.detail(for: position).map { ReferenceCardDetailView(detail: $0, flip: model.flip) }
  }

  // MARK: Private

  @Bindable private var model: ReferenceModel
}
