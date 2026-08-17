import 'dart:convert';

import 'package:nexo_core/nexo_core.dart';
import 'package:nexo_network/nexo_network.dart';
import 'package:test/test.dart';

void main() {
  late FakeClock clock;
  late PairingTokenVault vault;

  setUp(() {
    clock = FakeClock(DateTime.utc(2026, 8, 17, 12));
    vault = PairingTokenVault(clock: clock);
  });

  group('issue', () {
    test('mints 256 bits of entropy', () {
      final token = vault.issue(validity: const Duration(seconds: 120));

      expect(base64Url.decode(token), hasLength(32));
    });

    test('two tokens are never the same', () {
      final first = vault.issue(validity: const Duration(seconds: 120));
      final second = vault.issue(validity: const Duration(seconds: 120));

      expect(first, isNot(second));
    });

    test('replaces any previously outstanding token', () {
      final first = vault.issue(validity: const Duration(seconds: 120));
      vault.issue(validity: const Duration(seconds: 120));

      expect(
        vault.redeem(first).failureOrNull?.code,
        FailureCode.pairingTokenInvalid,
      );
    });
  });

  group('redeem', () {
    test('accepts the issued token', () {
      final token = vault.issue(validity: const Duration(seconds: 120));

      expect(vault.redeem(token).isOk, isTrue);
    });

    test('refuses a token that differs by one character', () {
      final token = vault.issue(validity: const Duration(seconds: 120));
      final tampered = 'A${token.substring(1)}' == token
          ? 'B${token.substring(1)}'
          : 'A${token.substring(1)}';

      expect(
        vault.redeem(tampered).failureOrNull?.code,
        FailureCode.pairingTokenInvalid,
      );
    });

    test('refuses a token of the wrong length', () {
      vault.issue(validity: const Duration(seconds: 120));

      expect(
        vault.redeem('short').failureOrNull?.code,
        FailureCode.pairingTokenInvalid,
      );
    });

    test('refuses a second redemption of the same token', () {
      final token = vault.issue(validity: const Duration(seconds: 120));
      vault.redeem(token);

      expect(
        vault.redeem(token).failureOrNull?.code,
        FailureCode.pairingTokenAlreadyUsed,
      );
    });

    test('refuses once the validity window has passed', () {
      final token = vault.issue(validity: const Duration(seconds: 120));
      clock.advance(const Duration(seconds: 121));

      expect(
        vault.redeem(token).failureOrNull?.code,
        FailureCode.pairingTokenExpired,
      );
    });

    test('accepts on the last instant of the window', () {
      final token = vault.issue(validity: const Duration(seconds: 120));
      clock.advance(const Duration(seconds: 119, milliseconds: 999));

      expect(vault.redeem(token).isOk, isTrue);
    });

    test('refuses when no token has been issued at all', () {
      expect(
        vault.redeem('anything').failureOrNull?.code,
        FailureCode.pairingTokenAlreadyUsed,
      );
    });

    test('an expired token is destroyed, not merely reported', () {
      final token = vault.issue(validity: const Duration(seconds: 120));
      clock.advance(const Duration(seconds: 121));
      vault.redeem(token);
      clock.set(DateTime.utc(2026, 8, 17, 12));

      // Winding the clock back must not resurrect it.
      expect(
        vault.redeem(token).failureOrNull?.code,
        FailureCode.pairingTokenAlreadyUsed,
      );
    });
  });

  test('clear destroys the outstanding token', () {
    final token = vault.issue(validity: const Duration(seconds: 120));
    vault.clear();

    expect(
      vault.redeem(token).failureOrNull?.code,
      FailureCode.pairingTokenAlreadyUsed,
    );
  });

  group('constantTimeEquals', () {
    test('is true only for identical byte sequences', () {
      expect(constantTimeEquals([1, 2, 3], [1, 2, 3]), isTrue);
      expect(constantTimeEquals([1, 2, 3], [1, 2, 4]), isFalse);
      expect(constantTimeEquals([1, 2, 3], [1, 2]), isFalse);
      expect(constantTimeEquals([], []), isTrue);
    });
  });
}
