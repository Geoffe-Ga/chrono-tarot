import SwiftUI

/// An empty watch app for the StoreKit tests to run in, never shipped.
///
/// StoreKit answers only a process that is an app. On watchOS 26, where the
/// tests run, it treats an app whose identifier ends in `.watchkitapp`, as
/// ChronoTarot's does, as the companion of an iPhone app that is not there:
/// approvals never arrive, simulated errors are ignored and purchases outlive
/// the test. So this app's identifier does not end that way. On watchOS 27.2
/// it would have to, and even then two tests fail (docs/adr/0036, #253).
@main
struct StoreTestHostApp: App {
  var body: some Scene {
    WindowGroup {
      EmptyView()
    }
  }
}
