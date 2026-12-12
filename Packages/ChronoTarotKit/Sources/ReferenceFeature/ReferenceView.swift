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
    .task(id: model.recents) { await model.saveRecents() }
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

  /// The first page once the deck is read: the cards last viewed above the
  /// groups (FR-REF-6), or while the wearer searches, the cards the search
  /// finds (FR-REF-5).
  @ViewBuilder
  var readyPage: some View {
    if model.isSearching {
      ReferenceSearchResults(results: model.results) { model.open($0) }
    } else {
      ReferenceGroupList(
        recents: model.recentRows,
        groups: model.groups,
        openCard: { model.open($0) },
        openGroup: { model.open($0) },
      )
    }
  }

  /// The page a route pushes.
  @ViewBuilder
  func destination(for route: ReferenceRoute) -> some View {
    switch route {
    case let .group(group):
      ReferenceCardList(
        rows: model.rows(in: group),
        focus: focusBinding(isAlwaysOn: isLuminanceReduced),
        stepFeedback: model.stepFeedback,
      ) { model.open($0) }
        .navigationTitle(Text(verbatim: model.groupName(group) ?? ""))

    case let .card(position):
      if let detail = detailView(for: position) {
        detail
      }
    }
  }

  /// A group's list's scroll position, bound to the model's focus. Each
  /// move carries `isAlwaysOn`, which the page reads from its environment as
  /// it draws the list, so the model knows at the moment of the move
  /// whether the screen is dimmed, and plays no detent if it is (UX-6).
  func focusBinding(isAlwaysOn: Bool) -> Binding<CardPosition?> {
    Binding { model.focusedCard } set: { model.moveFocus(to: $0, isAlwaysOn: isAlwaysOn) }
  }

  /// The detail page for the card at `position`, whose Flip turns that
  /// card in the model, or `nil` until the deck is read.
  func detailView(for position: CardPosition) -> ReferenceCardDetailView? {
    model.detail(for: position).map { ReferenceCardDetailView(detail: $0) { model.flip(position) } }
  }

  // MARK: Private

  @Bindable private var model: ReferenceModel

  /// Whether the screen is dimmed in Always On, which each Crown move hands
  /// the model so no detent plays then (UX-6).
  @Environment(\.isLuminanceReduced) private var isLuminanceReduced
}
