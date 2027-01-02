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
    .onChange(of: isLuminanceReduced, initial: true) { model.noteAlwaysOn(isLuminanceReduced) }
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
        lockedDecks: model.lockedDeckRows,
        openCard: { model.open($0) },
        openGroup: { model.open($0) },
        openLockedDeck: { model.open(lockedDeck: $0) },
      )
    }
  }

  /// The page a route pushes.
  @ViewBuilder
  func destination(for route: ReferenceRoute) -> some View {
    switch route {
    case let .group(group):
      cardList(model.rows(in: group)) { model.open($0) }
        .navigationTitle(Text(verbatim: model.groupName(group) ?? ""))

    case let .card(position):
      if let detail = detailView(for: position) {
        detail
      }

    case let .lockedDeck(id):
      cardList(model.rows(inLockedDeck: id)) { model.open($0, inLockedDeck: id) }
        .navigationTitle(Text(verbatim: model.name(ofLockedDeck: id) ?? ""))

    case let .previewCard(position, deck: id):
      if let detail = model.detail(for: position, inLockedDeck: id) {
        ReferenceCardDetailView(detail: detail, isArtOpen: $model[isArtOpenOn: route]) { model.flip(route) }
      }
    }
  }

  /// The detail page for the card at `position`, whose Flip turns that
  /// card in the model, or `nil` until the deck is read.
  func detailView(for position: CardPosition) -> ReferenceCardDetailView? {
    model.detail(for: position).map { detail in
      ReferenceCardDetailView(detail: detail, isArtOpen: $model[isArtOpenOn: .card(position)]) { model.flip(position) }
    }
  }

  // MARK: Private

  @Bindable private var model: ReferenceModel

  /// Whether the screen is dimmed in Always On, which the page tells the
  /// model as it changes, so no Crown detent plays then (UX-6).
  @Environment(\.isLuminanceReduced) private var isLuminanceReduced

  /// A list of cards the Crown steps through, each opened by `open`.
  private func cardList(
    _ rows: [ReferenceCardRow],
    open: @escaping @MainActor (CardPosition) -> Void,
  ) -> ReferenceCardList {
    ReferenceCardList(
      rows: rows,
      focus: $model.focusedCard,
      stepFeedback: model.stepFeedback,
      open: open,
    )
  }
}
