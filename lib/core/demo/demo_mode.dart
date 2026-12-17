/// Local mode: an in-app backend with a sample company, so the whole app —
/// sign-in included — works with no server at all.
///
/// **On by default.** Any address that passes `LoginPolicy` (by default, any
/// Gmail address with a password of 8+ characters) signs in as the owner of
/// the sample company; the eight sample role accounts are still there for
/// trying each role's permissions.
///
/// To talk to the real Plans server instead, switch it off at build time:
///   flutter run --dart-define=DEMO_MODE=false
///   flutter build apk --release --dart-define=DEMO_MODE=false
///
/// The flag is a compile-time constant: a build made with `DEMO_MODE=false`
/// contains no reachable local backend, and every request goes to the server.
library;

const bool kDemoMode = bool.fromEnvironment('DEMO_MODE', defaultValue: true);
