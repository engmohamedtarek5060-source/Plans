import 'package:flutter_test/flutter_test.dart';
import 'package:saudiaaaa/core/utils/validators.dart';
import 'package:saudiaaaa/features/auth/domain/policies/login_policy.dart';

void main() {
  group('LoginPolicy defaults', () {
    test('Gmail only, 8 characters minimum', () {
      expect(LoginPolicy.allowedEmailDomain, 'gmail.com');
      expect(LoginPolicy.minPasswordLength, 8);
    });
  });

  group('LoginPolicy.checkEmail', () {
    test('accepts any Gmail address, whatever the case or stray spaces', () {
      const valid = [
        'ahmed@gmail.com',
        'Ahmed.Ali@Gmail.com',
        '  sara.k+shop@gmail.com  ',
        'user123@GMAIL.COM',
        'a@gmail.com',
      ];
      for (final email in valid) {
        expect(LoginPolicy.checkEmail(email), isNull, reason: email);
      }
    });

    test('names the domain when the address is not on it', () {
      const elsewhere = [
        'ahmed@yahoo.com',
        'ahmed@gmail.co',
        'ahmed@gmail.com.eg',
        'ahmed@mail.gmail.com',
        'ahmed@gmail',
        'ahmed@',
        // No "@" at all: the useful hint is still the domain to add.
        'ahmed',
      ];
      for (final email in elsewhere) {
        expect(
          LoginPolicy.checkEmail(email),
          LoginProblem.emailWrongDomain,
          reason: email,
        );
      }
    });

    test('rejects addresses that are not addresses', () {
      const malformed = [
        '@gmail.com',
        'a b@gmail.com',
        'a@@gmail.com',
        'a@b@gmail.com',
        '.ahmed@gmail.com',
        'ahmed.@gmail.com',
        'ah..med@gmail.com',
      ];
      for (final email in malformed) {
        expect(
          LoginPolicy.checkEmail(email),
          LoginProblem.emailInvalid,
          reason: email,
        );
      }
    });

    test('reports a missing address as missing', () {
      expect(LoginPolicy.checkEmail(null), LoginProblem.emailRequired);
      expect(LoginPolicy.checkEmail('   '), LoginProblem.emailRequired);
    });
  });

  group('LoginPolicy.checkPassword', () {
    test('8 letters or digits or more pass', () {
      expect(LoginPolicy.checkPassword('12345678'), isNull);
      expect(LoginPolicy.checkPassword('abcdefgh'), isNull);
      expect(LoginPolicy.checkPassword('a1b2c3d4e5'), isNull);
      // Counted as the user sees it: eight Arabic letters are eight.
      expect(LoginPolicy.checkPassword('كلمةسرية'), isNull);
    });

    test('7 or fewer are too short', () {
      expect(LoginPolicy.checkPassword('1234567'), LoginProblem.passwordTooShort);
      expect(LoginPolicy.checkPassword('abc'), LoginProblem.passwordTooShort);
    });

    test('nothing, or only spaces, is missing', () {
      expect(LoginPolicy.checkPassword(null), LoginProblem.passwordRequired);
      expect(LoginPolicy.checkPassword(''), LoginProblem.passwordRequired);
      expect(
        LoginPolicy.checkPassword('         '),
        LoginProblem.passwordRequired,
      );
    });

    test('spaces inside a password count — it is not trimmed', () {
      expect(LoginPolicy.checkPassword('abc defg'), isNull);
    });
  });

  group('LoginPolicy.check', () {
    test('the email problem comes first', () {
      expect(
        LoginPolicy.check(email: 'a@yahoo.com', password: '1'),
        LoginProblem.emailWrongDomain,
      );
      expect(
        LoginPolicy.check(email: 'a@gmail.com', password: '1'),
        LoginProblem.passwordTooShort,
      );
      expect(
        LoginPolicy.check(email: 'a@gmail.com', password: '12345678'),
        isNull,
      );
    });
  });

  group('login form validators', () {
    test('email messages', () {
      expect(Validators.loginEmail('a@gmail.com', isArabic: false), isNull);
      expect(Validators.loginEmail('', isArabic: false), 'Enter your email');
      expect(
        Validators.loginEmail('a@yahoo.com', isArabic: false),
        'Use an email address ending in @gmail.com',
      );
      expect(
        Validators.loginEmail('a b@gmail.com', isArabic: false),
        'Enter a valid email address',
      );
      expect(
        Validators.loginEmail('a@yahoo.com', isArabic: true),
        contains('gmail.com'),
      );
    });

    test('password messages', () {
      expect(Validators.loginPassword('12345678', isArabic: false), isNull);
      expect(
        Validators.loginPassword('', isArabic: false),
        'Enter your password',
      );
      expect(
        Validators.loginPassword('1234567', isArabic: false),
        'Password must be at least 8 letters or digits',
      );
      expect(
        Validators.loginPassword('1234567', isArabic: true),
        'كلمة المرور يجب ألا تقل عن 8 أحرف أو أرقام',
      );
    });
  });
}
