import 'package:drift/drift.dart';

/// Metadata for installed plugins (Phase 0: Android-only, offline, non-financial).
/// Note: Intentionally omits an `installDir` column so restored databases never
/// carry stale absolute filesystem paths from another device. Paths are derived
/// dynamically from the host root directory + `pluginId` + `version`.
class InstalledPlugins extends Table {
  TextColumn get pluginId => text()();
  TextColumn get name => text()();
  TextColumn get activeVersion => text()();
  TextColumn get previousVersion => text().nullable()();
  TextColumn get pendingVersion => text().nullable()();

  /// One of: installing, updating, active, missing_files, disabled.
  TextColumn get installState =>
      text().withDefault(const Constant('active'))();

  /// True only after `activeVersion` has launched and signaled `bridge.ready`.
  BoolColumn get activeVerified =>
      boolean().withDefault(const Constant(false))();

  /// True only for packages verified against EZWallet's official ECDSA P-256 key.
  BoolColumn get isOfficialSigned =>
      boolean().withDefault(const Constant(false))();

  BoolColumn get enabled => boolean().withDefault(const Constant(true))();
  TextColumn get manifestJson => text()();
  TextColumn get packageSha256 => text()();
  DateTimeColumn get installedAt =>
      dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column> get primaryKey => {pluginId};
}

/// Isolated key-value storage scoped strictly per `pluginId`.
class PluginStorageEntries extends Table {
  TextColumn get pluginId => text()();
  TextColumn get storageKey => text()();
  TextColumn get valueJson => text()();
  IntColumn get byteSize => integer()();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column> get primaryKey => {pluginId, storageKey};
}

/// Host-side tamper-proof receipts for deduplicating plugin transaction proposals.
class PluginProposalReceipts extends Table {
  TextColumn get pluginId => text()();
  TextColumn get idempotencyKey => text()();

  /// One of: 'transaction', 'pending_inbox'.
  TextColumn get targetType => text()();
  TextColumn get targetId => text()();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column> get primaryKey => {pluginId, idempotencyKey};
}
