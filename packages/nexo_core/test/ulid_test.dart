import 'dart:math';

import 'package:nexo_core/nexo_core.dart';
import 'package:test/test.dart';

void main() {
  group('UlidGenerator', () {
    test('produces 26 Crockford base32 characters', () {
      final id = UlidGenerator().generate();
      expect(id.length, 26);
      expect(RegExp(r'^[0-9A-HJKMNP-TV-Z]{26}$').hasMatch(id), isTrue,
          reason: '$id should contain no I, L, O or U');
    });

    test('is monotonic within a single millisecond', () {
      // The property that matters: two transfers created in the same
      // millisecond must still sort in creation order.
      final frozen = DateTime.utc(2026, 8, 17, 12);
      final gen = UlidGenerator(now: () => frozen);

      final ids = List.generate(1000, (_) => gen.generate());
      final sorted = [...ids]..sort();

      expect(ids, equals(sorted), reason: 'ids must sort in generation order');
      expect(ids.toSet().length, 1000, reason: 'ids must be unique');
    });

    test('sorts by time across milliseconds', () {
      var t = DateTime.utc(2026, 8, 17, 12);
      final gen = UlidGenerator(now: () => t);

      final first = gen.generate();
      t = t.add(const Duration(milliseconds: 1));
      final second = gen.generate();

      expect(first.compareTo(second), lessThan(0));
    });

    test('round-trips the timestamp', () {
      final when = DateTime.utc(2026, 8, 17, 12, 34, 56, 789);
      final id = UlidGenerator(now: () => when).generate();

      expect(ulidTimestamp(id), when);
    });

    test('rejects malformed input rather than guessing', () {
      expect(ulidTimestamp('too-short'), isNull);
      expect(ulidTimestamp('I' * 26), isNull, reason: 'I is not in the alphabet');
    });

    test('does not collide across independent generators', () {
      final frozen = DateTime.utc(2026, 8, 17, 12);
      final a = UlidGenerator(now: () => frozen, random: Random(1));
      final b = UlidGenerator(now: () => frozen, random: Random(2));

      final ids = {
        ...List.generate(100, (_) => a.generate()),
        ...List.generate(100, (_) => b.generate()),
      };
      expect(ids.length, 200);
    });
  });

  group('redact', () {
    test('keeps a correlatable prefix and hides the rest', () {
      expect(redact('supersecrettoken'), 'supers…(16)');
    });

    test('never echoes a short secret in full', () {
      expect(redact('abc'), '***(3)');
    });

    test('handles null and empty', () {
      expect(redact(null), '<null>');
      expect(redact(''), '<empty>');
    });
  });

  group('Result', () {
    test('maps only the success branch', () {
      expect(const Ok(2).map((v) => v * 2), const Ok(4));

      const failure = NexoFailure(code: FailureCode.unknown, message: 'x');
      expect(const Err<int>(failure).map((v) => v * 2).isOk, isFalse);
    });

    test('folds both branches', () {
      expect(const Ok(1).fold((v) => 'ok', (f) => 'err'), 'ok');
      expect(
        const Err<int>(NexoFailure(code: FailureCode.unknown, message: 'x'))
            .fold((v) => 'ok', (f) => 'err'),
        'err',
      );
    });
  });
}
