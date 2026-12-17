/// The sign-in rule of this build: which email addresses may sign in and the
/// shortest password accepted.
///
/// One source of truth for both sides of the login: the form uses it for
/// inline feedback, and the local backend enforces the very same rule, so a
/// request that slips past the form (a test, a stale build) is still refused.
/// Pure Dart — no Flutter, no I/O — so it is trivially testable.
///
/// Defaults: a Gmail address and a password of at least 8 characters. Both
/// can be changed per build without touching code:
///
/// ```
/// flutter run --dart-define=LOGIN_EMAIL_DOMAIN=company.sa
/// flutter run --dart-define=LOGIN_MIN_PASSWORD_LENGTH=10
/// ```
///
/// An empty `LOGIN_EMAIL_DOMAIN` accepts any well-formed address.
library;

/// Why a pair of credentials is not acceptable, most fundamental first.
enum LoginProblem {
  emailRequired,
  emailInvalid,

  /// Well-formed, but not on [LoginPolicy.allowedEmailDomain].
  emailWrongDomain,
  passwordRequired,
  passwordTooShort,
}

abstract final class LoginPolicy {
  /// The only domain allowed to sign in, lower-case, without the `@`.
  static const String allowedEmailDomain = String.fromEnvironment(
    'LOGIN_EMAIL_DOMAIN',
    defaultValue: 'gmail.com',
  );

  /// Counted in characters as the user sees them (Unicode code points), so an
  /// Arabic password is measured the same way as a Latin one.
  static const int minPasswordLength = int.fromEnvironment(
    'LOGIN_MIN_PASSWORD_LENGTH',
    defaultValue: 8,
  );

  /// Letters, digits and the punctuation real mailboxes use; no leading or
  /// trailing punctuation. Consecutive dots are rejected separately.
  static final RegExp _localPart =
      RegExp(r"^[a-z0-9](?:[a-z0-9._%+'-]*[a-z0-9])?$");

  /// At least two dot-separated labels (`gmail.com`, `mail.company.sa`).
  static final RegExp _domain = RegExp(
    r'^[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?'
    r'(?:\.[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?)+$',
  );

  /// Addresses are compared case-insensitively and without the stray spaces a
  /// password manager or a paste can add.
  static String normalizeEmail(String? raw) =>
      (raw ?? '').trim().toLowerCase();

  static LoginProblem? checkEmail(String? raw) {
    final email = normalizeEmail(raw);
    if (email.isEmpty) return LoginProblem.emailRequired;

    final domainRule = allowedEmailDomain.trim().toLowerCase();
    final at = email.indexOf('@');
    // "ahmed" with no domain at all: the useful hint is the domain to add.
    if (at < 0) {
      return domainRule.isEmpty
          ? LoginProblem.emailInvalid
          : LoginProblem.emailWrongDomain;
    }
    if (at == 0 || at != email.lastIndexOf('@')) {
      return LoginProblem.emailInvalid;
    }

    final local = email.substring(0, at);
    final domain = email.substring(at + 1);
    if (!_localPart.hasMatch(local) || local.contains('..')) {
      return LoginProblem.emailInvalid;
    }
    if (domainRule.isNotEmpty) {
      return domain == domainRule ? null : LoginProblem.emailWrongDomain;
    }
    return _domain.hasMatch(domain) ? null : LoginProblem.emailInvalid;
  }

  /// Not trimmed: spaces inside a password are part of it. A password made of
  /// spaces only is treated as missing.
  static LoginProblem? checkPassword(String? raw) {
    final password = raw ?? '';
    if (password.trim().isEmpty) return LoginProblem.passwordRequired;
    if (password.runes.length < minPasswordLength) {
      return LoginProblem.passwordTooShort;
    }
    return null;
  }

  /// The first problem with the pair, or null when it may sign in.
  static LoginProblem? check({
    required String email,
    required String password,
  }) =>
      checkEmail(email) ?? checkPassword(password);
}
