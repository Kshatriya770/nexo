import 'package:nexo_network/nexo_network.dart';
import 'package:test/test.dart';

void main() {
  group('isLinkLocal', () {
    test('recognises the whole fe80::/10 range, not just the fe80: prefix', () {
      expect(isLinkLocal('fe80::1c2d'), isTrue);
      expect(isLinkLocal('FE80::1C2D'), isTrue);
      expect(isLinkLocal('fe90::1'), isTrue);
      expect(isLinkLocal('feaf::1'), isTrue);
      expect(isLinkLocal('febf::1'), isTrue);
    });

    test('does not catch unique-local or global addresses', () {
      expect(isLinkLocal('fec0::1'), isFalse);
      expect(isLinkLocal('fd00::1'), isFalse);
      expect(isLinkLocal('2001:db8::1'), isFalse);
    });

    test('recognises IPv4 link-local', () {
      expect(isLinkLocal('169.254.1.1'), isTrue);
      expect(isLinkLocal('192.168.1.24'), isFalse);
    });

    test('tolerates a scope suffix', () {
      expect(isLinkLocal('fe80::1c2d%en0'), isTrue);
    });
  });

  group('connectionCandidates', () {
    test('drops link-local addresses, which Dart cannot connect to', () {
      expect(connectionCandidates(['fe80::1c2d', '192.168.1.24']), [
        '192.168.1.24',
      ]);
    });

    test('prefers IPv4 over routable IPv6', () {
      expect(connectionCandidates(['2001:db8::1', '192.168.1.24']), [
        '192.168.1.24',
        '2001:db8::1',
      ]);
    });

    test('keeps unique-local IPv6 when there is no IPv4', () {
      expect(connectionCandidates(['fd00::1']), ['fd00::1']);
    });

    test('is empty when every address is link-local, so the caller reports the '
        'peer unreachable rather than emitting a socket error', () {
      expect(connectionCandidates(['fe80::1', 'fe80::2']), isEmpty);
    });

    test('drops anything that is not an IP address at all', () {
      expect(connectionCandidates(['not-an-address', '10.0.0.5']), [
        '10.0.0.5',
      ]);
    });

    test('deduplicates while preserving order', () {
      expect(connectionCandidates(['10.0.0.5', '10.0.0.5', '10.0.0.6']), [
        '10.0.0.5',
        '10.0.0.6',
      ]);
    });
  });
}
