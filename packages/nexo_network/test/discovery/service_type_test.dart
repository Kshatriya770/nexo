import 'package:nexo_network/nexo_network.dart';
import 'package:test/test.dart';

void main() {
  test('the advertised service type is exactly the protocol string', () {
    // Android's NsdManager validates the type against a regex that accepts
    // `_nexo._tcp` and `_nexo._tcp.` but rejects `_nexo._tcp.local` outright —
    // the framework appends `.local` itself.
    expect(nexoServiceType, '_nexo._tcp');
    expect(nexoServiceType, isNot(endsWith('.')));
    expect(nexoServiceType, isNot(contains('local')));
  });

  group('normalizeServiceType', () {
    // The value handed back by discovery is not the string that was passed in.
    // Both major Flutter plugins strip stray dots defensively for this reason.
    test('strips a trailing dot', () {
      expect(normalizeServiceType('_nexo._tcp.'), '_nexo._tcp');
    });

    test('strips a .local domain suffix', () {
      expect(normalizeServiceType('_nexo._tcp.local'), '_nexo._tcp');
      expect(normalizeServiceType('_nexo._tcp.local.'), '_nexo._tcp');
    });

    test('lowercases, because DNS labels are case-insensitive', () {
      expect(normalizeServiceType('_Nexo._TCP'), '_nexo._tcp');
    });

    test('leaves an already-normal type alone', () {
      expect(normalizeServiceType('_nexo._tcp'), '_nexo._tcp');
    });

    test('does not turn another service into ours', () {
      expect(normalizeServiceType('_http._tcp'), isNot(nexoServiceType));
    });
  });

  group('instanceNameFor', () {
    test('is derived from the fingerprint and carries no personal name', () {
      final name = instanceNameFor('MFZWI3DBONSGYYLTMRWGC43ENRQXGZDM');

      expect(name, 'nexo-MFZWI3D');
      expect(name, isNot(contains(' ')));
    });
  });
}
