/// Nexo's pure domain model.
///
/// No Flutter, no dart:io, no database, no network. If something here needs to
/// know about a socket or a table, it belongs in another package.
library;

export 'src/clipboard.dart';
export 'src/device.dart';
export 'src/enums.dart';
export 'src/sync.dart';
export 'src/transfer.dart';
export 'src/transfer_state_machine.dart';
