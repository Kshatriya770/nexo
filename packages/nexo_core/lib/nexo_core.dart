/// Shared primitives used by every other Nexo package.
///
/// This package must stay small and dependency-free. Anything that knows about
/// devices, transfers or clipboards belongs in `nexo_domain`, not here.
library;

export 'src/clock.dart';
export 'src/failure.dart';
export 'src/logging.dart';
export 'src/result.dart';
export 'src/ulid.dart';
