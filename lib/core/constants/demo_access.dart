/// The public demo account behind "Try the demo (CFO 360)" on the login
/// screen — the same account and the same `POST /auth/login` the website's
/// demo button uses.
///
/// These are not secrets: the website ships them to every visitor. Keep the
/// demo account read-only / periodically reset on the backend, and never give
/// it access to a real company.
///
/// Overridable per build, or switched off entirely:
///   flutter build apk --dart-define=ENABLE_DEMO_LOGIN=false
library;

const bool kEnableDemoLogin =
    bool.fromEnvironment('ENABLE_DEMO_LOGIN', defaultValue: true);

const String kDemoEmail = String.fromEnvironment(
  'DEMO_EMAIL',
  defaultValue: 'cfo@plansksa.cloud',
);

const String kDemoPassword = String.fromEnvironment(
  'DEMO_PASSWORD',
  defaultValue: 'CfoDemo@2026',
);
