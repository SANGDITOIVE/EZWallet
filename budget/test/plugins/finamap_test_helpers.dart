import 'dart:ffi';
import 'dart:io';

import 'package:drift/drift.dart';
import 'package:sqlite3/open.dart';

/// Shared Windows SQLite FFI setup for Drift in-memory unit tests.
/// Mirrors `test/plugins/plugin_db_migration_test.dart`.
void setupWindowsSqliteForTests() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  if (Platform.isWindows) {
    final winSqlite = File(r'C:\Windows\System32\winsqlite3.dll');
    if (winSqlite.existsSync()) {
      open.overrideFor(
        OperatingSystem.windows,
        () => DynamicLibrary.open(winSqlite.path),
      );
    }
  }
}
