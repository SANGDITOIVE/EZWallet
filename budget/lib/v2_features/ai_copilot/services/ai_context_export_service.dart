import 'dart:convert';

import 'package:budget/database/tables.dart';
import 'package:budget/struct/currencyFunctions.dart';
import 'package:budget/struct/settings.dart';
import 'package:budget/v2_features/ai_copilot/engines/ai_subscription_audit_engine.dart';
import 'package:budget/v2_features/ai_copilot/l10n/ai_copilot_l10n.dart';
import 'package:budget/v2_features/ai_copilot/widgets/ai_copilot_ui_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

enum AiContextExportFormat { markdown, json }

class AiContextExportBundle {
  final AiContextExportFormat format;
  final int days;
  final bool hideSensitiveNotes;
  final String content;
  final int byteCount;
  final int estimatedTokens;
  final int transactionCount;

  const AiContextExportBundle({
    required this.format,
    required this.days,
    required this.hideSensitiveNotes,
    required this.content,
    required this.byteCount,
    required this.estimatedTokens,
    required this.transactionCount,
  });

  double get sizeKb => byteCount / 1024.0;
}

/// Feature #10: 1-tap AI Context Pack export (Markdown & JSON) for pasting
/// straight into personal AI tools (ChatGPT, Claude, Gemini, NotebookLM...).
/// Keeps all transaction notes BY DEFAULT; optional `hideSensitiveNotes` defaults OFF.
class AiContextExportService {
  AiContextExportService._();

  static const List<int> supportedDays = <int>[30, 90, 180, 365];

  static double _safeRatio(
    AllWallets allWallets,
    String walletFk,
    Map<String, dynamic> settings,
  ) {
    if (allWallets.list.isEmpty) return 1.0;
    try {
      return amountRatioToPrimaryCurrencyGivenPk(
        allWallets,
        walletFk,
        appStateSettingsPassed: settings,
      );
    } catch (_) {
      return 1.0;
    }
  }

  static String _isoDate(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  static Future<AiContextExportBundle> buildBundle(
    FinanceDatabase db,
    AllWallets allWallets, {
    required int days,
    AiContextExportFormat format = AiContextExportFormat.markdown,
    bool hideSensitiveNotes = false,
    DateTime? now,
    Map<String, dynamic>? settings,
  }) async {
    final currentNow = now ?? DateTime.now();
    final safeDays = supportedDays.contains(days) ? days : 30;
    final cutoff = currentNow.subtract(Duration(days: safeDays));
    Map<String, dynamic> resolvedSettings = settings ?? const <String, dynamic>{};
    if (settings == null) {
      try {
        resolvedSettings = appStateSettings;
      } catch (_) {}
    }
    final currency = (resolvedSettings['selectedCurrency'] ?? 'VND').toString();

    final cats = await db.getAllCategories(includeSubCategories: true);
    final catNames = {for (final c in cats) c.categoryPk: c.name};
    final walletNames = {for (final w in allWallets.list) w.walletPk: w.name};

    final allTxs = await db.select(db.transactions).get();
    final walletBalances = <String, double>{};
    for (final tx in allTxs) {
      if (!tx.paid) continue;
      walletBalances[tx.walletFk] = (walletBalances[tx.walletFk] ?? 0) + tx.amount;
    }

    final windowTxs = allTxs
        .where((tx) =>
            tx.paid &&
            tx.categoryFk != '0' &&
            tx.pairedTransactionFk == null &&
            !tx.dateCreated.isBefore(cutoff) &&
            !tx.dateCreated.isAfter(currentNow.add(const Duration(days: 1))))
        .toList()
      ..sort((a, b) => b.dateCreated.compareTo(a.dateCreated));

    double totalIncome = 0;
    double totalExpense = 0;
    final catTotals = <String, double>{};
    for (final tx in windowTxs) {
      final converted =
          tx.amount.abs() * _safeRatio(allWallets, tx.walletFk, resolvedSettings);
      if (tx.income) {
        totalIncome += converted;
      } else {
        totalExpense += converted;
        final cName = catNames[tx.categoryFk] ?? 'Other';
        catTotals[cName] = (catTotals[cName] ?? 0) + converted;
      }
    }
    final topCats = catTotals.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    final subReport = await AiSubscriptionAuditEngine.audit(
      db,
      allWallets,
      lookbackDays: safeDays < 180 ? 180 : safeDays,
      now: currentNow,
      settings: resolvedSettings,
    );

    final txListJson = windowTxs.take(150).map((tx) {
      final amt =
          tx.amount.abs() * _safeRatio(allWallets, tx.walletFk, resolvedSettings);
      return <String, dynamic>{
        'date': _isoDate(tx.dateCreated),
        'name': tx.name,
        'type': tx.income ? 'income' : 'expense',
        'amount': amt.round(),
        'category': catNames[tx.categoryFk] ?? '',
        'wallet': walletNames[tx.walletFk] ?? '',
        if (!hideSensitiveNotes && tx.note.trim().isNotEmpty)
          'note': tx.note.trim(),
      };
    }).toList(growable: false);

    final walletsJson = allWallets.list
        .map((w) => {
              'name': w.name,
              'currency': w.currency ?? currency,
              'balance': (walletBalances[w.walletPk] ?? 0).round(),
            })
        .toList(growable: false);

    final String content;
    if (format == AiContextExportFormat.json) {
      content = const JsonEncoder.withIndent('  ').convert({
        'generatedAt': _isoDate(currentNow),
        'periodDays': safeDays,
        'currency': currency,
        'notesHidden': hideSensitiveNotes,
        'summary': {
          'income': totalIncome.round(),
          'expense': totalExpense.round(),
          'net': (totalIncome - totalExpense).round(),
          'transactionCount': windowTxs.length,
        },
        'wallets': walletsJson,
        'topExpenseCategories': [
          for (final e in topCats.take(15))
            {'category': e.key, 'amount': e.value.round()},
        ],
        'subscriptions': subReport.toCompactJson(),
        'recentTransactions': txListJson,
      });
    } else {
      final sb = StringBuffer()
        ..writeln('# EZWallet AI Context (${safeDays}d)')
        ..writeln('Generated: ${_isoDate(currentNow)} · Currency: $currency · Notes hidden: $hideSensitiveNotes')
        ..writeln()
        ..writeln('## Summary')
        ..writeln('- Income: ${totalIncome.round()} $currency')
        ..writeln('- Expense: ${totalExpense.round()} $currency')
        ..writeln('- Net: ${(totalIncome - totalExpense).round()} $currency')
        ..writeln('- Transactions: ${windowTxs.length}')
        ..writeln()
        ..writeln('## Wallets');
      for (final w in walletsJson) {
        sb.writeln('- ${w['name']}: ${w['balance']} ${w['currency']}');
      }
      sb
        ..writeln()
        ..writeln('## Top Expense Categories');
      for (final e in topCats.take(12)) {
        sb.writeln('- ${e.key}: ${e.value.round()} $currency');
      }
      sb
        ..writeln()
        ..writeln('## Subscriptions')
        ..writeln(
          '- Tracked: ${subReport.trackedCount} · Est. ${subReport.monthlyBurn.round()}/mo (${subReport.annualizedBurn.round()}/yr) · Flags: ${subReport.findings.length}',
        );
      for (final f in subReport.findings.take(8)) {
        sb.writeln('  - [${f.kind.name}] ${f.serviceName}: ${f.monthlyEquivalent.round()}/mo');
      }
      sb
        ..writeln()
        ..writeln('## Recent Transactions (up to 150)')
        ..writeln('| Date | Name | Category | Wallet | Amount |${hideSensitiveNotes ? '' : ' Note |'}')
        ..writeln('|---|---|---|---|---:|${hideSensitiveNotes ? '' : '---|'}');
      for (final t in txListJson) {
        final sign = t['type'] == 'income' ? '+' : '-';
        final noteCol = hideSensitiveNotes
            ? ''
            : ' ${(t['note'] ?? '').toString().replaceAll('\n', ' ').replaceAll('|', '/')} |';
        sb.writeln(
          '| ${t['date']} | ${(t['name'] ?? '').toString().replaceAll('|', '/')} | ${t['category']} | ${t['wallet']} | $sign${t['amount']} |$noteCol',
        );
      }
      content = sb.toString();
    }

    final bytes = utf8.encode(content).length;
    final tokens = (content.length / 4).ceil();
    return AiContextExportBundle(
      format: format,
      days: safeDays,
      hideSensitiveNotes: hideSensitiveNotes,
      content: content,
      byteCount: bytes,
      estimatedTokens: tokens,
      transactionCount: windowTxs.length,
    );
  }

  /// Opens a clean 1-tap export sheet with range chips, format switch,
  /// optional "Hide sensitive notes" toggle (defaults OFF), token/KB preview,
  /// Copy and Share buttons.
  static Future<void> showExportSheet(
    BuildContext context, {
    required FinanceDatabase db,
  }) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => AiCopilotThemeScope(
        child: _AiContextExportSheet(db: db),
      ),
    );
  }
}

class _AiContextExportSheet extends StatefulWidget {
  final FinanceDatabase db;
  const _AiContextExportSheet({required this.db});

  @override
  State<_AiContextExportSheet> createState() => _AiContextExportSheetState();
}

class _AiContextExportSheetState extends State<_AiContextExportSheet> {
  int _days = 30;
  AiContextExportFormat _format = AiContextExportFormat.markdown;
  bool _hideNotes = false; // Default OFF per user decision
  bool _loading = true;
  AiContextExportBundle? _bundle;

  @override
  void initState() {
    super.initState();
    _rebuild();
  }

  Future<void> _rebuild() async {
    setState(() => _loading = true);
    try {
      final wallets = await widget.db.getAllWallets();
      final aw = AllWallets(
        list: wallets,
        indexedByPk: {for (final w in wallets) w.walletPk: w},
      );
      final b = await AiContextExportService.buildBundle(
        widget.db,
        aw,
        days: _days,
        format: _format,
        hideSensitiveNotes: _hideNotes,
      );
      if (mounted) {
        setState(() {
          _bundle = b;
          _loading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = AiCopilotPalette.of(context);
    final l = AiCopilotL10n.of(context);
    final b = _bundle;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            l.t('Xuất dữ liệu cho AI', 'Export AI Context Pack'),
            style: TextStyle(
              fontSize: 16.5,
              fontWeight: FontWeight.w700,
              color: p.textPrimary,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            l.t(
              'Gói gọn dữ liệu sạch để dán thẳng vào ChatGPT, Claude, Gemini...',
              'Clean bundle ready to paste into ChatGPT, Claude, Gemini...',
            ),
            style: TextStyle(fontSize: 12.5, color: p.textSecondary),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 6,
            children: [
              for (final d in AiContextExportService.supportedDays)
                ChoiceChip(
                  label: Text('${d}d'),
                  selected: _days == d,
                  onSelected: (_) {
                    if (_days == d) return;
                    _days = d;
                    _rebuild();
                  },
                ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              ChoiceChip(
                label: const Text('Markdown'),
                selected: _format == AiContextExportFormat.markdown,
                onSelected: (_) {
                  if (_format == AiContextExportFormat.markdown) return;
                  _format = AiContextExportFormat.markdown;
                  _rebuild();
                },
              ),
              const SizedBox(width: 8),
              ChoiceChip(
                label: const Text('JSON'),
                selected: _format == AiContextExportFormat.json,
                onSelected: (_) {
                  if (_format == AiContextExportFormat.json) return;
                  _format = AiContextExportFormat.json;
                  _rebuild();
                },
              ),
            ],
          ),
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            value: _hideNotes,
            title: Text(
              l.t('Ẩn ghi chú nhạy cảm', 'Hide sensitive notes'),
              style: TextStyle(fontSize: 13.5, color: p.textPrimary),
            ),
            onChanged: (v) {
              _hideNotes = v ?? false;
              _rebuild();
            },
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: p.surfaceElevated,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: p.border, width: 0.75),
            ),
            child: _loading || b == null
                ? const Center(
                    child: SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  )
                : Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        l.t(
                          '${b.transactionCount} giao dịch',
                          '${b.transactionCount} transactions',
                        ),
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: p.textPrimary,
                          fontFeatures: kAiTabularNums,
                        ),
                      ),
                      Text(
                        '${b.sizeKb.toStringAsFixed(1)} KB · ~${b.estimatedTokens} tokens',
                        style: TextStyle(
                          fontSize: 12,
                          color: p.textSecondary,
                          fontFeatures: kAiTabularNums,
                        ),
                      ),
                    ],
                  ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: b == null
                      ? null
                      : () async {
                          await Clipboard.setData(
                            ClipboardData(text: b.content),
                          );
                          if (!context.mounted) return;
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                l.t('Đã sao chép gói dữ liệu AI.', 'AI context copied.'),
                              ),
                            ),
                          );
                        },
                  icon: const Icon(Icons.copy_rounded, size: 16),
                  label: Text(l.t('Sao chép', 'Copy')),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: p.pillSelectedBg,
                    foregroundColor: p.pillSelectedFg,
                  ),
                  onPressed: b == null
                      ? null
                      : () async {
                          await Share.share(
                            b.content,
                            subject: 'EZWallet AI Context (${b.days}d)',
                          );
                        },
                  icon: const Icon(Icons.share_rounded, size: 16),
                  label: Text(l.t('Chia sẻ', 'Share')),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
