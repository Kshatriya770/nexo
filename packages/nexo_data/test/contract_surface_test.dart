import 'package:nexo_data/nexo_data.dart';
import 'package:test/test.dart';

import 'support/fixtures.dart';

/// Exercises the repositories *through the interface types*, which is how the
/// Lead's DI layer will hold them.
///
/// A concrete class can supply defaults that its interface does not declare —
/// and then `repo.history()` compiles against the implementation and fails to
/// compile against the contract. That mismatch is invisible in this package
/// and only shows up when the app wires everything together.
void main() {
  test('optional parameters are usable through the contract types', () async {
    final db = newTestDatabase();

    final TransferRepository transfers = DriftTransferRepository(db);
    final ClipboardRepository clipboard = DriftClipboardRepository(db);

    expectOk(await transfers.history());
    expectOk(await clipboard.recent());
    expect(clipboard.watchRecent(), isNotNull);
  });
}
