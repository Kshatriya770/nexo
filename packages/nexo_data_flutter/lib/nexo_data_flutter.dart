/// The Flutter connection for Nexo's database.
///
/// This package exists so `nexo_data` can stay pure Dart. Everything that
/// needs a Flutter plugin — the platform directory, the background isolate —
/// is here, and nothing else is. `nexo_data`'s tests therefore run against
/// real SQLite under `dart test`, without a device or a Flutter binding.
library;

import 'package:drift_flutter/drift_flutter.dart';
import 'package:nexo_data/nexo_data.dart';

/// Opens the app's database.
///
/// `driftDatabase(name:)` resolves the platform's application-documents
/// directory and opens SQLite through `NativeDatabase.createBackgroundConnection`
/// — that is, on a **background isolate**, by default. That default matters
/// more than it looks: on the main isolate a long history query or a clipboard
/// sweep would block the frame the user is looking at.
///
/// Deliberately *not* using `sqlite3_flutter_libs` directly: it is an empty EOL
/// stub, and `sqlite3` 3.x bundles SQLite through Dart build hooks with no
/// native build configuration (ADR-003). `drift_flutter` still lists it as a
/// transitive dependency; that is drift's packaging decision, and not something
/// this repository depends on directly.
///
/// The caller owns the returned database and must `close()` it. There is
/// intentionally no singleton here: ownership belongs to the app's DI layer,
/// which the Lead owns.
///
/// Set [shareAcrossIsolates] only if a *Dart* isolate other than the main one
/// ever touches the database — drift then synchronises stream queries and
/// serialises transactions across them, at the cost of shuttling table updates
/// between isolates. Android's clipboard foreground service is native Kotlin,
/// not a Dart isolate, so it does not need this.
NexoDatabase openNexoDatabase({
  String name = 'nexo',
  bool shareAcrossIsolates = false,
}) {
  return NexoDatabase(
    driftDatabase(
      name: name,
      native: DriftNativeOptions(shareAcrossIsolates: shareAcrossIsolates),
    ),
  );
}
