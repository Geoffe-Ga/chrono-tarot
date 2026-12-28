import Testing

/// Every test in this target. They take turns, across all the suites inside
/// this one, because the simulator has one test store and they all use it.
///
/// The time limit ends a wait for something that never comes, because each
/// wait here ends when its task is cancelled (#228).
///
/// The store's certificate is made before the first of them, whichever that is.
@Suite(.serialized, .timeLimit(.minutes(1)), .signingCertificate)
struct StoreKitTests {}
