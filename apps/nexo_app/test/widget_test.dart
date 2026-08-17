import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexo_app/src/app.dart';
import 'package:nexo_app/src/providers/app_providers.dart';
import 'package:nexo_app/src/widgets/identity_glyph.dart';
import 'package:nexo_data/nexo_data.dart';

/// The app opens a real on-disk database, which a widget test has no platform
/// for. Overriding it with in-memory SQLite keeps these tests hermetic while
/// still exercising the genuine repository code rather than a mock.
ProviderScope _app() => ProviderScope(
      overrides: [
        databaseProvider.overrideWithValue(NexoDatabase(inMemoryExecutor())),
      ],
      child: const NexoApp(),
    );

void main() {
  testWidgets('app boots and shows the four navigation destinations',
      (tester) async {
    await tester.pumpWidget(_app());
    await tester.pump();

    expect(find.text('Nexo'), findsWidgets);
    for (final label in ['Home', 'Devices', 'History', 'Settings']) {
      expect(find.text(label), findsOneWidget, reason: '$label should be in nav');
    }
  });

  testWidgets('identity generation is announced rather than shown as a bare '
      'spinner', (tester) async {
    await tester.pumpWidget(_app());
    await tester.pump();

    // First launch generates a keypair, which is not instant. The user must be
    // told what is happening.
    expect(find.textContaining('identity'), findsWidgets);
  });

  group('IdentityGlyph', () {
    testWidgets('renders for a well-formed fingerprint', (tester) async {
      await tester.pumpWidget(const MaterialApp(
        home: IdentityGlyph(fingerprint: 'MFZWI3DBONSGYYLTMRWGC43ENRQXGZDM'),
      ));
      expect(find.byType(IdentityGlyph), findsOneWidget);
    });

    testWidgets('does not crash on an empty or malformed fingerprint',
        (tester) async {
      // A glyph is drawn beside identity that may have failed to load; it must
      // degrade rather than take the screen down with it.
      await tester.pumpWidget(const MaterialApp(
        home: Column(
          children: [
            IdentityGlyph(fingerprint: ''),
            IdentityGlyph(fingerprint: '!!!! not base32 !!!!'),
          ],
        ),
      ));
      expect(tester.takeException(), isNull);
    });
  });
}
