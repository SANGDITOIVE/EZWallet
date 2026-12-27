import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../database/tables.dart';
import '../../struct/databaseGlobal.dart';

/// Shared Riverpod provider for the local Drift `FinanceDatabase`.
/// Overridden in `main.dart` and unit/widget tests.
final v2DatabaseProvider = Provider<FinanceDatabase?>((ref) => null);

/// Incremented whenever a local Drift mutation occurs (wired via
/// `V2ChangelogRecorder.onDatabaseChangedForWidgets` in `main.dart`) so
/// Riverpod widgets can invalidate or refresh cleanly without mixing Provider.
final ledgerRevisionProvider = StateProvider<int>((ref) => 0);

/// Reactive stream of all wallets exposed through Riverpod so Consumer widgets
/// don't have to import `package:provider`.
final allWalletsAsyncProvider = StreamProvider<AllWallets>((ref) {
  final db = ref.watch(v2DatabaseProvider) ?? database;
  return db.watchAllWallets().map(
        (list) => AllWallets(
          list: list,
          indexedByPk: {for (final w in list) w.walletPk: w},
        ),
      );
});

/// Synchronous convenience accessor returning the latest `AllWallets` snapshot
/// (or an empty `AllWallets` while the stream initializes).
final allWalletsOrEmptyProvider = Provider<AllWallets>((ref) {
  return ref.watch(allWalletsAsyncProvider).valueOrNull ??
      AllWallets(list: const [], indexedByPk: const {});
});
