import 'package:nexo_network/nexo_network.dart';
import 'package:test/test.dart';

void main() {
  const macFingerprint = 'MFZWI3DBONSGYYLTMRWGC43ENRQXGZDM';
  const androidFingerprint = 'AAZWI3DBONSGYYLTMRWGC43ENRQXGZDM';

  test('both devices compute the same value regardless of argument order', () {
    expect(
      shortAuthString(macFingerprint, androidFingerprint),
      shortAuthString(androidFingerprint, macFingerprint),
    );
  });

  test('is six characters', () {
    expect(shortAuthString(macFingerprint, androidFingerprint), hasLength(6));
  });

  test('is base32 uppercase, so it can be read aloud without ambiguity', () {
    expect(
      shortAuthString(macFingerprint, androidFingerprint),
      matches(RegExp(r'^[A-Z2-7]{6}$')),
    );
  });

  test('a different peer produces a different value', () {
    expect(
      shortAuthString(macFingerprint, androidFingerprint),
      isNot(
        shortAuthString(macFingerprint, 'ZZZWI3DBONSGYYLTMRWGC43ENRQXGZDM'),
      ),
    );
  });

  test('is stable across calls', () {
    expect(
      shortAuthString(macFingerprint, androidFingerprint),
      shortAuthString(macFingerprint, androidFingerprint),
    );
  });
}
