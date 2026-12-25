// native.dart
import 'package:budget/database/tables.dart';
import 'package:budget/struct/databaseGlobal.dart';
import 'package:drift/native.dart';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as p;
import 'package:drift/drift.dart';
import 'dart:io';

Future<FinanceDatabase> constructDb(String dbName,
    {Uint8List? initialDataWeb}) async {
  // the LazyDatabase util lets us find the right location for the file async.
  final db = LazyDatabase(() async {
    // put the database file, called db.sqlite here, into the documents folder
    // for your app.
    final dbFolder = await getApplicationDocumentsDirectory();
    final file = File(p.join(dbFolder.path, dbName + '.sqlite'));
    return NativeDatabase.createInBackground(
      file,
      setup: (rawDb) {
        rawDb.execute('PRAGMA busy_timeout = 5000;');
        try {
          final modeResult = rawDb.select('PRAGMA journal_mode;');
          final currentMode = modeResult.isNotEmpty
              ? (modeResult.first.values.first?.toString().toLowerCase() ?? '')
              : '';
          if (currentMode != 'wal') {
            rawDb.execute('PRAGMA journal_mode = WAL;');
          }
        } catch (_) {
          // Never abort DB open if another connection briefly holds a lock.
        }
        try {
          rawDb.execute('PRAGMA synchronous = NORMAL;');
          rawDb.execute('PRAGMA cache_size = -16000;');
          rawDb.execute('PRAGMA temp_store = MEMORY;');
        } catch (_) {}
      },
    );
  });
  return FinanceDatabase(db);
}

Future<void> deleteDbFiles(String dbName) async {
  final dbFolder = await getApplicationDocumentsDirectory();
  for (final suffix in const ['', '-wal', '-shm']) {
    final file = File(p.join(dbFolder.path, '$dbName.sqlite$suffix'));
    if (await file.exists()) {
      await file.delete();
    }
  }
}

Future<DBFileInfo> getCurrentDBFileInfo() async {
  if (sharedPreferences.getBool('demo_mode_active_v1') == true) {
    throw StateError('Backup/export is disabled while in Demo Mode.');
  }
  Uint8List dbFileBytes;
  late Stream<List<int>> mediaStream;

  final dbFolder = await getApplicationDocumentsDirectory();
  final dbFile = File(p.join(dbFolder.path, 'db.sqlite'));
  // Ensure any WAL frames are flushed into db.sqlite before exporting a backup.
  try {
    await database.customStatement('PRAGMA wal_checkpoint(TRUNCATE);');
  } catch (_) {}
  //print("FILE SIZE:" + (dbFile.lengthSync() / 1e+6).toString());
  dbFileBytes = await dbFile.readAsBytes();
  mediaStream = Stream.value(List<int>.from(dbFileBytes));

  return DBFileInfo(dbFileBytes, mediaStream);
}

Future overwriteDefaultDB(Uint8List dataStore) async {
  if (sharedPreferences.getBool('demo_mode_active_v1') == true) {
    throw StateError('Restore is disabled while in Demo Mode.');
  }
  // Close the active database & background isolate first so all SQLite handles
  // and WAL/SHM locks are cleanly released before replacing db.sqlite.
  try {
    await database.close();
  } catch (_) {}
  final dbFolder = await getApplicationDocumentsDirectory();
  final dbFile = File(p.join(dbFolder.path, 'db.sqlite'));
  final walFile = File(p.join(dbFolder.path, 'db.sqlite-wal'));
  final shmFile = File(p.join(dbFolder.path, 'db.sqlite-shm'));
  if (await walFile.exists()) await walFile.delete();
  if (await shmFile.exists()) await shmFile.delete();
  await dbFile.writeAsBytes(dataStore, flush: true);
  // we need to be able to sync with others after the restore
  await sharedPreferences.setString("dateOfLastSyncedWithClient", "{}");
}
