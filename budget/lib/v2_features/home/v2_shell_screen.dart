import 'dart:convert';

import 'package:easy_localization/easy_localization.dart';
import 'package:drift/drift.dart'
    show OrderingTerm, Value, leftOuterJoin;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:uuid/uuid.dart';

import '../../struct/databaseGlobal.dart';
import '../../database/tables.dart';
import '../../v2_core/responsive/v2_breakpoints.dart';
import '../../v2_core/theme/v2_theme.dart';
import '../../v2_core/widgets/v2_shimmer_and_empty.dart';
import '../../v2_data/db/vnd_amount_mapper.dart';
import '../../v2_data/sync/delta_sync_engine.dart';
import '../../v2_data/sync/hlc_clock.dart';
import '../charts/cashflow_chart_card.dart';
import '../charts/charts_dashboard_page.dart';
import '../charts/charts_providers.dart';
import '../charts/v2_accounting_engine.dart';
import '../inbox_swipe/inbox_swipe_controller.dart';
import '../inbox_swipe/inbox_swipe_page.dart';
import '../../v2_core/ai/ai_receipt_scanner.dart';
import '../home/quick_add_bar.dart';
import '../receipt_ocr/ocr_scanner_page.dart';
import '../stocks/sheets/add_stock_trade_sheet.dart';
import '../receipt_ocr/share_intent_bridge.dart';
import '../settings_auto/android_permissions_page.dart';

final v2ThemeModeProvider = StateProvider<ThemeMode>((ref) => ThemeMode.light);
final v2SelectedTabProvider = StateProvider<int>((ref) => 0);

class V2OverviewTransaction {
  final String id;
  final String title;
  final int amountMinor;
  final bool isIncome;
  final bool isTransfer;
  final bool isRefund;
  final String category;

  const V2OverviewTransaction({
    required this.id,
    required this.title,
    required this.amountMinor,
    required this.isIncome,
    required this.category,
    this.isTransfer = false,
    this.isRefund = false,
  });
}

/// Live Drift stream of approved ledger transactions mapped into `V2OverviewTransaction`.
/// Returns an empty stream cleanly when `v2DatabaseProvider` is null (e.g. isolated UI tests).
final v2ApprovedTransactionsProvider =
    StreamProvider.autoDispose<List<V2OverviewTransaction>>((ref) {
  final db = ref.watch(v2DatabaseProvider);
  if (db == null) {
    return Stream.value(const <V2OverviewTransaction>[]);
  }

  final query = db.select(db.transactions).join([
    leftOuterJoin(
      db.categories,
      db.categories.categoryPk.equalsExp(db.transactions.categoryFk),
    ),
  ])
    ..orderBy([OrderingTerm.desc(db.transactions.dateCreated)]);

  return query.watch().map((rows) {
    if (rows.isEmpty) return const <V2OverviewTransaction>[];
    return rows.map((row) {
      final tx = row.readTable(db.transactions);
      final cat = row.readTableOrNull(db.categories);
      final isTransfer = V2AccountingEngine.classifyIsTransfer(
        pairedTransactionFk: tx.pairedTransactionFk,
        budgetFksExclude: tx.budgetFksExclude,
      );
      final isRefund = V2AccountingEngine.classifyIsRefund(
        isTransfer: isTransfer,
        isIncome: tx.income,
        categoryFk: tx.categoryFk,
        note: tx.note,
        budgetFksExclude: tx.budgetFksExclude,
      );
      return V2OverviewTransaction(
        id: tx.transactionPk,
        title: tx.name,
        amountMinor: VndAmountMapper.fromCashewDouble(tx.amount),
        isIncome: tx.income,
        isTransfer: isTransfer,
        isRefund: isRefund,
        category: isTransfer
            ? 'v2.shell.internal_transfer'.tr()
            : (isRefund
                ? 'v2.shell.refund'.tr()
                : (cat?.name ?? tx.categoryFk)),
      );
    }).toList();
  });
});

/// Theme-aware wrapper so legacy Cashew pages can open `V2ShellScreen`
/// without importing `flutter_riverpod` directly (avoiding `Provider`/`Consumer`
/// symbol collisions with legacy `package:provider`).
class V2ThemeHost extends ConsumerWidget {
  const V2ThemeHost({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final Brightness brightness = Theme.of(context).brightness;
    return Theme(
      data: brightness == Brightness.dark
          ? V2Theme.amoledDark()
          : V2Theme.light(),
      child: const V2ShellScreen(),
    );
  }
}

/// Phase 1 Responsive Shell connecting Overview (live Drift + 500-item smooth scroll),
/// Tinder Inbox (Phase 4), Charts placeholder, and Auto/Sync Settings.
class V2ShellScreen extends ConsumerWidget {
  final List<V2OverviewTransaction> sampleTransactions;

  const V2ShellScreen({
    super.key,
    this.sampleTransactions = const [],
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tabIndex = ref.watch(v2SelectedTabProvider);
    final inboxCount = ref.watch(
      inboxSwipeControllerProvider.select((s) => s.pendingCount),
    );
    final liveTransactions = sampleTransactions.isNotEmpty
        ? sampleTransactions
        : (ref.watch(v2ApprovedTransactionsProvider).valueOrNull ??
            const <V2OverviewTransaction>[]);

    Widget body;
    switch (tabIndex) {
      case 0:
        body = _OverviewTab(
          transactions: liveTransactions,
          showDesktopChartPreview: sampleTransactions.isEmpty,
        );
        break;
      case 1:
        body = const InboxSwipePage();
        break;
      case 2:
        body = const ChartsDashboardPage();
        break;
      case 3:
      default:
        body = const AndroidPermissionsAndSyncPage();
        break;
    }

    return V2AdaptiveScaffold(
      selectedIndex: tabIndex,
      onSelectIndex: (i) => ref.read(v2SelectedTabProvider.notifier).state = i,
      pendingBadgeCount: inboxCount,
      onPrimaryAction: () => _openQuickAddDialog(context, ref),
      body: body,
    );
  }

  Future<void> _openQuickAddDialog(BuildContext context, WidgetRef ref) async {
    final db = ref.read(v2DatabaseProvider);
    if (db == null) {
      ref.read(v2SelectedTabProvider.notifier).state = 1;
      return;
    }

    final titleCtrl = TextEditingController();
    final amountCtrl = TextEditingController();
    final ocrProvider = ref.read(receiptOcrProvider);
    final supportsOfflineOcr = ocrProvider.supportsOfflineOcr;
    String direction = 'expense';

    Future<void> runOcrFromSource(
      BuildContext ctx,
      StateSetter setSheetState,
      ImageSource source,
    ) async {
      if (source == ImageSource.camera) {
        Navigator.of(ctx).pop();
        if (!context.mounted) return;
        final outcome = await OcrScannerPage.open(
          context,
          returnParsedOnly: false,
          autoReturnOnResult: true,
          prefs: sharedPreferences,
          onOpenStockOrderPrefill: (navCtx, order) {
            showAddStockTradeSheet(navCtx, prefillOrder: order);
          },
        );
        if (outcome != null &&
            context.mounted &&
            outcome.scanResult.documentKind !=
                ReceiptDocumentKind.stockTradeOrder) {
          await openReceiptScanResultPopup(context, outcome.scanResult);
        }
        return;
      }
      final picker = ImagePicker();
      final picked = await picker.pickImage(
        source: source,
        imageQuality: 90,
        maxWidth: 1800,
      );
      if (picked == null || !ctx.mounted) return;
      final pickedBytes = await picked.readAsBytes();
      if (!ctx.mounted) return;
      Navigator.of(ctx).pop();
      if (!context.mounted) return;
      final outcome = await OcrScannerPage.open(
        context,
        returnParsedOnly: false,
        autoReturnOnResult: true,
        prefs: sharedPreferences,
        initialGalleryPath: picked.path,
        initialGalleryBytes: pickedBytes.isNotEmpty ? pickedBytes : null,
        onOpenStockOrderPrefill: (navCtx, order) {
          showAddStockTradeSheet(navCtx, prefillOrder: order);
        },
      );
      if (outcome != null &&
          context.mounted &&
          outcome.scanResult.documentKind !=
              ReceiptDocumentKind.stockTradeOrder) {
        await openReceiptScanResultPopup(context, outcome.scanResult);
      }
    }

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (sheetCtx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            final bottomInset = MediaQuery.viewInsetsOf(ctx).bottom;
            return Padding(
              padding: EdgeInsets.fromLTRB(20, 18, 20, 20 + bottomInset),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('v2.shell.quick_add_title'.tr(),
                      style: Theme.of(ctx).textTheme.titleLarge),
                  const SizedBox(height: 6),
                  Text(
                    supportsOfflineOcr
                        ? 'v2.shell.quick_add_desc_ocr'.tr()
                        : 'v2.shell.quick_add_desc_manual'.tr(),
                    style: Theme.of(ctx).textTheme.bodyMedium,
                  ),
                  const SizedBox(height: 12),
                  if (supportsOfflineOcr)
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () => runOcrFromSource(
                              ctx,
                              setSheetState,
                              ImageSource.camera,
                            ),
                            icon: const Icon(Icons.photo_camera_outlined),
                            label: Text('v2.shell.scan_receipt'.tr()),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () => runOcrFromSource(
                              ctx,
                              setSheetState,
                              ImageSource.gallery,
                            ),
                            icon: const Icon(Icons.photo_library_outlined),
                            label: Text('v2.shell.pick_photo'.tr()),
                          ),
                        ),
                      ],
                    )
                  else
                    OutlinedButton.icon(
                      onPressed: () => runOcrFromSource(
                        ctx,
                        setSheetState,
                        ImageSource.gallery,
                      ),
                      icon: const Icon(Icons.image_outlined),
                      label: Text('v2.shell.attach_receipt'.tr()),
                    ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: titleCtrl,
                    decoration: InputDecoration(
                      labelText: 'v2.shell.merchant_label'.tr(),
                      border: const OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: amountCtrl,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(
                      labelText: 'v2.shell.amount_label'.tr(),
                      suffixText: '₫',
                      border: const OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  SegmentedButton<String>(
                    segments: [
                      ButtonSegment(
                          value: 'expense',
                          label: Text('v2.shell.expense'.tr())),
                      ButtonSegment(
                          value: 'income',
                          label: Text('v2.shell.income'.tr())),
                    ],
                    selected: {direction},
                    onSelectionChanged: (sel) =>
                        setSheetState(() => direction = sel.first),
                  ),
                  const SizedBox(height: 16),
                  FilledButton.icon(
                    onPressed: () async {
                            final amount = int.tryParse(amountCtrl.text
                                    .replaceAll(RegExp(r'[^0-9]'), '')) ??
                                0;
                            final title = titleCtrl.text.trim();
                            if (amount <= 0 || title.isEmpty) return;
                            final now = DateTime.now().toUtc();
                            final id = const Uuid().v4();
                            final dedupeHash =
                                'manual_${now.microsecondsSinceEpoch}_$amount';
                            final snippet =
                                'v2.shell.quick_add_snippet'.tr(args: [title]);
                            await db.into(db.pendingTransactions).insert(
                                  PendingTransactionsCompanion.insert(
                                    id: id,
                                    source: 'ocr',
                                    merchantOrTitle: title,
                                    amountMinor: amount,
                                    direction: direction,
                                    suggestedWalletId: const Value('0'),
                                    suggestedCategoryId: const Value('other'),
                                    confidence: const Value(1.0),
                                    dedupeHash: dedupeHash,
                                    occurredAt: now,
                                    createdAt: now,
                                    sanitizedSnippet: snippet,
                                  ),
                                );
                            await db.into(db.syncChangelog).insert(
                                  SyncChangelogCompanion.insert(
                                    opId: const Uuid().v4(),
                                    deviceId: 'local_device',
                                    entityType: 'pending_transaction',
                                    entityId: id,
                                    opType: 'upsert',
                                    payloadJson: jsonEncode({
                                      'id': id,
                                      'source': 'ocr',
                                      'raw_app_pkg': null,
                                      'merchant_or_title': title,
                                      'amount_minor': amount,
                                      'direction': direction,
                                      'paired_pending_id': null,
                                      'suggested_wallet_id': '0',
                                      'suggested_category_id': 'other',
                                      'confidence': 1.0,
                                      'dedupe_hash': dedupeHash,
                                      'status': 'pending',
                                      'occurred_at': now.toIso8601String(),
                                      'created_at': now.toIso8601String(),
                                      'sanitized_snippet': snippet,
                                    }),
                                    hlcTimestamp: HlcClock(deviceId: 'local_device')
                                        .tick()
                                        .serialize(),
                                  ),
                                );
                            ref
                                .read(syncControllerProvider.notifier)
                                .notifyLocalMutation();
                            await ref
                                .read(inboxSwipeControllerProvider.notifier)
                                .refresh();
                            if (ctx.mounted) Navigator.of(ctx).pop();
                            ref.read(v2SelectedTabProvider.notifier).state = 1;
                          },
                    icon: const Icon(Icons.add_task_rounded),
                    label: Text('v2.shell.add_to_queue'.tr()),
                  ),
                ],
              ),
            );
          },
        );
      },
    );

    titleCtrl.dispose();
    amountCtrl.dispose();
  }
}

class _OverviewTab extends ConsumerWidget {
  final List<V2OverviewTransaction> transactions;
  final bool showDesktopChartPreview;

  const _OverviewTab({
    required this.transactions,
    this.showDesktopChartPreview = true,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.v2Colors;
    final themeMode = ref.watch(v2ThemeModeProvider);
    final syncState = ref.watch(syncControllerProvider);

    var grossIncome = 0;
    var grossExpense = 0;
    var totalRefunds = 0;
    for (final tx in transactions) {
      if (tx.isTransfer) continue;
      if (tx.isRefund) {
        totalRefunds += tx.amountMinor;
      } else if (tx.isIncome) {
        grossIncome += tx.amountMinor;
      } else {
        grossExpense += tx.amountMinor;
      }
    }
    final netExpense = grossExpense > totalRefunds ? grossExpense - totalRefunds : 0;
    final netBalance = grossIncome - netExpense;

    final master = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  'v2.shell.overview_title'.tr(),
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
              if (syncState.phase == SyncUiPhase.syncing)
                const Padding(
                  padding: EdgeInsets.only(right: 8),
                  child: SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                ),
              IconButton(
                tooltip: 'v2.shell.toggle_theme'.tr(),
                onPressed: () {
                  ref.read(v2ThemeModeProvider.notifier).state =
                      themeMode == ThemeMode.dark
                          ? ThemeMode.light
                          : ThemeMode.dark;
                },
                icon: Icon(
                  themeMode == ThemeMode.dark
                      ? Icons.light_mode_outlined
                      : Icons.dark_mode_outlined,
                ),
              ),
            ],
          ),
        ),
        if (transactions.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: V2GlassContainer(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Row(
                children: [
                  Expanded(
                    child: _MetricCell(
                      label: 'v2.shell.income_label'.tr(),
                      value: VndAmountMapper.formatVnd(grossIncome),
                      color: c.income,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _MetricCell(
                      label: 'v2.shell.net_expense'.tr(),
                      value: VndAmountMapper.formatVnd(netExpense),
                      color: c.expense,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _MetricCell(
                      label: 'v2.shell.balance_diff'.tr(),
                      value: VndAmountMapper.formatVnd(
                        netBalance.abs(),
                        showSign: true,
                        isIncome: netBalance >= 0,
                      ),
                      color: netBalance >= 0 ? c.income : c.expense,
                    ),
                  ),
                ],
              ),
            ),
          ),
        Expanded(
          child: transactions.isEmpty
              ? V2EmptyState(
                  icon: Icons.receipt_long_outlined,
                  title: 'v2.shell.empty_title'.tr(),
                  description: 'v2.shell.empty_desc'.tr(),
                )
              : ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: transactions.length,
                  itemBuilder: (context, index) {
                    final tx = transactions[index];
                    final amountColor = tx.isTransfer
                        ? c.transfer
                        : (tx.isIncome ? c.income : c.expense);
                    return Container(
                      margin: const EdgeInsets.only(bottom: 10),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 10),
                      decoration: BoxDecoration(
                        color: c.surfaceElevated,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: c.borderSubtle),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  tx.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: Theme.of(context).textTheme.titleMedium,
                                ),
                                Text(
                                  tx.category,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: Theme.of(context).textTheme.labelSmall,
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 12),
                          Text(
                            VndAmountMapper.formatVnd(
                              tx.amountMinor,
                              showSign: !tx.isTransfer,
                              isIncome: tx.isIncome,
                            ),
                            style: V2Theme.tabularAmountStyle(
                              context,
                              color: amountColor,
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
        ),
      ],
    );

    final isDesktop = V2Breakpoints.of(context) == V2DeviceClass.desktop;
    final Widget detailWidget = (isDesktop && showDesktopChartPreview)
        ? Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                child: CashflowChartCard(
                  buckets: ref.watch(v2ChartsDataProvider).cashflow,
                  compact: true,
                ),
              ),
              const Expanded(child: InboxSwipePage()),
            ],
          )
        : const InboxSwipePage();

    return V2MasterDetailLayout(
      master: master,
      detail: detailWidget,
    );
  }
}

class _MetricCell extends StatelessWidget {
  final String label;
  final String value;
  final Color color;

  const _MetricCell({
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: Theme.of(context).textTheme.labelSmall,
        ),
        const SizedBox(height: 2),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            value,
            maxLines: 1,
            style: V2Theme.tabularAmountStyle(
              context,
              fontSize: 14,
              color: color,
            ),
          ),
        ),
      ],
    );
  }
}
