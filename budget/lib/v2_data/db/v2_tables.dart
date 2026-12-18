import 'package:drift/drift.dart';

/// Staging Inbox queue table (`pending_transactions`) as specified in `kehoach.md` 3.2.
/// Automated sources (Notification, OCR, MCP) write here first — NEVER directly
/// to Cashew's main `Transactions` ledger.
@DataClassName('PendingTransactionEntry')
class PendingTransactions extends Table {
  TextColumn get id => text()();
  TextColumn get source => text()(); // notification | ocr | mcp
  TextColumn get rawAppPkg => text().nullable()();
  TextColumn get merchantOrTitle => text()();
  IntColumn get amountMinor => integer()(); // VNĐ integer
  TextColumn get direction => text()(); // expense | income | transfer
  TextColumn get pairedPendingId => text().nullable()();
  TextColumn get suggestedWalletId => text().nullable()();
  TextColumn get suggestedCategoryId => text().nullable()();
  RealColumn get confidence => real().withDefault(const Constant(0.0))();
  TextColumn get dedupeHash => text().unique()();
  TextColumn get status =>
      text().withDefault(const Constant('pending'))(); // pending | approved | dismissed
  DateTimeColumn get occurredAt => dateTime()();
  DateTimeColumn get createdAt => dateTime()();
  TextColumn get sanitizedSnippet => text()();

  @override
  Set<Column> get primaryKey => {id};
}

/// 0-token local merchant -> category/wallet learning table (`merchant_category_rules`).
@DataClassName('MerchantCategoryRuleEntry')
class MerchantCategoryRules extends Table {
  TextColumn get id => text()();
  TextColumn get normalizedMerchant => text().unique()();
  TextColumn get categoryId => text()();
  TextColumn get walletId => text().nullable()();
  IntColumn get hitCount => integer().withDefault(const Constant(1))();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}

/// 0-token spam/ignore filter rules (`ignore_rules`).
@DataClassName('IgnoreRuleEntry')
class IgnoreRules extends Table {
  TextColumn get id => text()();
  TextColumn get packageName => text().nullable()();
  TextColumn get keywordRegex => text()();
  IntColumn get hitCount => integer().withDefault(const Constant(1))();
  BoolColumn get enabled => boolean().withDefault(const Constant(true))();

  @override
  Set<Column> get primaryKey => {id};
}

/// Append-only local delta log for Phase 2 Google Drive Delta Sync (`sync_changelog`).
@DataClassName('SyncChangelogEntry')
class SyncChangelog extends Table {
  TextColumn get opId => text()();
  TextColumn get deviceId => text()();
  TextColumn get entityType => text()();
  TextColumn get entityId => text()();
  TextColumn get opType => text()(); // upsert | delete
  TextColumn get payloadJson => text()();
  TextColumn get hlcTimestamp => text()();
  DateTimeColumn get syncedAt => dateTime().nullable()();

  @override
  Set<Column> get primaryKey => {opId};
}
