import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';

/// A real, in-memory SQLite database.
///
/// Repository tests run against this rather than against mocks. A mocked DAO
/// proves the repository calls it; it proves nothing about indexes, type
/// converters, `ON CONFLICT` behaviour or transaction semantics, which is
/// where persistence bugs actually live (PRD §44).
QueryExecutor inMemoryExecutor({bool logStatements = false}) =>
    NativeDatabase.memory(logStatements: logStatements);

/// A database file, for pure-Dart contexts that already know where to put it.
///
/// Flutter apps must not use this: they get `driftDatabase(name:)` from
/// `nexo_data_flutter`, which resolves the platform directory and runs SQLite
/// on a background isolate.
QueryExecutor fileExecutor(File file, {bool logStatements = false}) =>
    NativeDatabase(file, logStatements: logStatements);
