import 'package:nexo_security/nexo_security.dart';

/// How long does minting a device identity actually take?
///
/// This runs on the main isolate today, so the answer is also how long the UI
/// is frozen on first launch.
void main() {
  IdentityFactory.generate(commonName: 'warmup');
  for (var i = 0; i < 3; i++) {
    final sw = Stopwatch()..start();
    IdentityFactory.generate(commonName: 'nexo-bench');
    sw.stop();
    print('identity generation: ${sw.elapsedMilliseconds} ms');
  }
}
