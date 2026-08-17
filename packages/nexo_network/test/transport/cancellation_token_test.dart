import 'package:nexo_network/nexo_network.dart';
import 'package:test/test.dart';

void main() {
  test('starts uncancelled', () {
    expect(CancellationToken().isCancelled, isFalse);
  });

  test('reports cancellation', () {
    final token = CancellationToken()..cancel();

    expect(token.isCancelled, isTrue);
  });

  test('completes its future when cancelled', () async {
    final token = CancellationToken();

    token.cancel();

    await expectLater(token.whenCancelled, completes);
  });

  test('a token cancelled before anyone listened still completes', () async {
    final token = CancellationToken()..cancel();

    await expectLater(token.whenCancelled, completes);
  });

  test('cancelling twice is harmless', () {
    final token = CancellationToken()..cancel();

    expect(token.cancel, returnsNormally);
  });

  test('throwIfCancelled raises a typed cancellation, never a bare error', () {
    final token = CancellationToken()..cancel();

    expect(token.throwIfCancelled, throwsA(isA<TransferCancelledException>()));
  });

  test('throwIfCancelled does nothing while live', () {
    expect(CancellationToken().throwIfCancelled, returnsNormally);
  });
}
