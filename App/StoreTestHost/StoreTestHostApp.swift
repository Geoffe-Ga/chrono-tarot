import SwiftUI

/// An empty watch app for the StoreKit tests to run in, never shipped.
///
/// StoreKit answers only a process that is an app, and it treats an app whose
/// identifier ends in `.watchkitapp`, as ChronoTarot's does, as the companion
/// of an iPhone app that is not there: approvals never arrive, simulated
/// errors are ignored and purchases outlive the test (docs/adr/0036).
@main
struct StoreTestHostApp: App {
  var body: some Scene {
    WindowGroup {
      EmptyView()
    }
  }
}
