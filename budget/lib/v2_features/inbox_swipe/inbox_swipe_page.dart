import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../v2_core/theme/v2_theme.dart';
import '../../v2_core/widgets/v2_shimmer_and_empty.dart';
import '../../v2_data/db/vnd_amount_mapper.dart';
import '../receipt_ocr/share_intent_bridge.dart';
import 'inbox_swipe_controller.dart';
import 'quick_edit_sheet.dart';
import 'tinder_card_swiper.dart';

class InboxSwipePage extends ConsumerWidget {
  final bool showTitle;
  final bool embeddedInCashew;
  final double bottomListPadding;
  final VoidCallback? onScanReceiptTap;

  const InboxSwipePage({
    super.key,
    this.showTitle = true,
    this.embeddedInCashew = false,
    this.bottomListPadding = 8,
    this.onScanReceiptTap,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(inboxSwipeControllerProvider);
    final controller = ref.read(inboxSwipeControllerProvider.notifier);
    final c = context.v2Colors;

    ref.listen<OcrIngestionResult?>(v2LastOcrResultProvider, (prev, next) {
      if (next == null || !next.parsed.needsManualReview) return;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!context.mounted) return;
        ref.read(v2LastOcrResultProvider.notifier).state = null;
        final items = ref.read(inboxSwipeControllerProvider).items;
        final match = items.where((e) => e.primary.id == next.entry.id).toList();
        if (match.isNotEmpty) {
          _openQuickEdit(context, controller, match.first);
        }
      });
    });

    return Padding(
      padding: EdgeInsets.fromLTRB(
        16,
        embeddedInCashew ? 12 : 16,
        16,
        embeddedInCashew ? 8 : 16,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (showTitle)
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'v2.inbox.queue_title'.tr(args: ['${state.pendingCount}']),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 2),
                Text(
                  'v2.inbox.swipe_hint'.tr(),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                const SizedBox(height: 10),
              ],
            ),
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 10,
            runSpacing: 8,
            children: [
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: SegmentedButton<InboxViewMode>(
                  showSelectedIcon: false,
                  segments: [
                    ButtonSegment(
                      value: InboxViewMode.tinderDeck,
                      icon: const Icon(Icons.style_outlined, size: 18),
                      label: Text('v2.inbox.view_cards'.tr()),
                    ),
                    ButtonSegment(
                      value: InboxViewMode.compactList,
                      icon: const Icon(Icons.view_list_rounded, size: 18),
                      label: Text('v2.inbox.view_list'.tr()),
                    ),
                  ],
                  selected: {state.viewMode},
                  onSelectionChanged: (sel) => controller.setViewMode(sel.first),
                ),
              ),
              if (onScanReceiptTap != null)
                FilledButton.tonalIcon(
                  onPressed: onScanReceiptTap,
                  icon: const Icon(Icons.document_scanner_outlined, size: 18),
                  label: Text('v2.inbox.scan_receipt'.tr()),
                ),
            ],
          ),
          if (state.ignoreSuggestion != null) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: c.warning.withOpacity(0.12),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: c.warning.withOpacity(0.4)),
              ),
              child: Row(
                children: [
                  Icon(Icons.filter_alt_outlined, color: c.warning),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'v2.inbox.ignore_suggestion_prompt'
                          .tr(args: [state.ignoreSuggestion!.displayTitle]),
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  ),
                  TextButton(
                    onPressed: () => controller
                        .acceptIgnoreSuggestion(state.ignoreSuggestion!),
                    child: Text('v2.inbox.auto_block'.tr()),
                  ),
                  IconButton(
                    onPressed: controller.dismissIgnoreSuggestionBanner,
                    icon: const Icon(Icons.close_rounded, size: 18),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 16),
          Expanded(
            child: state.isLoading
                ? const V2SkeletonList()
                : state.items.isEmpty
                    ? V2EmptyState(
                        icon: Icons.mark_email_read_outlined,
                        title: 'v2.inbox.empty_title'.tr(),
                        description: 'v2.inbox.empty_desc'.tr(),
                      )
                    : state.viewMode == InboxViewMode.tinderDeck
                        ? Center(
                            child: TinderCardSwiper(
                              items: state.items,
                              onSwipeRight: (item) =>
                                  _handleApprove(context, controller, item),
                              onSwipeLeft: (item) =>
                                  controller.dismissLeft(item),
                              onSwipeUpOrTap: (item) =>
                                  _openQuickEdit(context, controller, item),
                            ),
                          )
                        : ListView.separated(
                            padding: EdgeInsets.only(bottom: bottomListPadding),
                            itemCount: state.items.length,
                            separatorBuilder: (_, __) =>
                                const SizedBox(height: 10),
                            itemBuilder: (context, index) {
                              final item = state.items[index];
                              final p = item.primary;
                              return Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 12, vertical: 12),
                                decoration: BoxDecoration(
                                  color: c.surfaceElevated,
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(color: c.borderSubtle),
                                ),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: InkWell(
                                        onTap: () => _openQuickEdit(
                                            context, controller, item),
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              p.merchantOrTitle,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: Theme.of(context)
                                                  .textTheme
                                                  .titleMedium,
                                            ),
                                            const SizedBox(height: 4),
                                            Text(
                                              '${item.sourceLabel} • ${_categoryDisplay(p.suggestedCategoryId)}',
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: Theme.of(context)
                                                  .textTheme
                                                  .labelSmall,
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    ConstrainedBox(
                                      constraints:
                                          const BoxConstraints(maxWidth: 92),
                                      child: FittedBox(
                                        fit: BoxFit.scaleDown,
                                        alignment: Alignment.centerRight,
                                        child: Text(
                                          VndAmountMapper.formatVnd(
                                            p.amountMinor,
                                            showSign: !item.isTransferPair,
                                            isIncome: p.direction == 'income',
                                          ),
                                          style: V2Theme.tabularAmountStyle(
                                            context,
                                            color: item.isTransferPair
                                                ? c.transfer
                                                : (p.direction == 'income'
                                                    ? c.income
                                                    : c.expense),
                                          ),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 4),
                                    IconButton(
                                      visualDensity: VisualDensity.compact,
                                      padding: EdgeInsets.zero,
                                      constraints: const BoxConstraints(
                                          minWidth: 36, minHeight: 36),
                                      style: IconButton.styleFrom(
                                        tapTargetSize:
                                            MaterialTapTargetSize.shrinkWrap,
                                      ),
                                      onPressed: () =>
                                          controller.dismissLeft(item),
                                      icon: Icon(Icons.close_rounded,
                                          color: c.expense),
                                    ),
                                    IconButton(
                                      visualDensity: VisualDensity.compact,
                                      padding: EdgeInsets.zero,
                                      constraints: const BoxConstraints(
                                          minWidth: 36, minHeight: 36),
                                      style: IconButton.styleFrom(
                                        tapTargetSize:
                                            MaterialTapTargetSize.shrinkWrap,
                                      ),
                                      onPressed: () => _handleApprove(
                                          context, controller, item),
                                      icon: Icon(Icons.check_circle_rounded,
                                          color: c.income),
                                    ),
                                  ],
                                ),
                              );
                            },
                          ),
          ),
        ],
      ),
    );
  }

  Future<void> _handleApprove(
    BuildContext context,
    InboxSwipeController controller,
    InboxCardItem item,
  ) async {
    if (item.primary.amountMinor <= 0) {
      await _openQuickEdit(context, controller, item);
      return;
    }
    final undo = await controller.approveRight(item);
    if (!context.mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          duration: const Duration(seconds: 4),
          content: Text(
            'v2.inbox.approved_snackbar'.tr(args: [
              VndAmountMapper.formatVnd(item.primary.amountMinor),
              item.primary.merchantOrTitle,
            ]),
          ),
          action: SnackBarAction(
            label: 'v2.common.undo'.tr(),
            onPressed: () => controller.undoApprove(undo),
          ),
        ),
      );
  }

  String _categoryDisplay(String? id) {
    switch (id) {
      case 'coffee':
        return 'v2.cat.coffee'.tr();
      case 'food':
        return 'v2.cat.food'.tr();
      case 'transport':
        return 'v2.cat.transport'.tr();
      case 'groceries':
        return 'v2.cat.groceries'.tr();
      case 'bills':
        return 'v2.cat.bills'.tr();
      case 'refund':
        return 'v2.cat.refund'.tr();
      case null:
      case 'other':
        return 'v2.cat.other'.tr();
      default:
        return id;
    }
  }

  Future<void> _openQuickEdit(
    BuildContext context,
    InboxSwipeController controller,
    InboxCardItem item,
  ) async {
    final result = await showModalBottomSheet<QuickEditResult>(
      context: context,
      isScrollControlled: true,
      builder: (_) => QuickEditSheet(item: item),
    );
    if (result != null) {
      await controller.quickEdit(
        item,
        merchantOrTitle: result.merchantOrTitle,
        amountMinor: result.amountMinor,
        direction: result.direction,
        walletId: result.walletId,
        categoryId: result.categoryId,
        isRefund: result.isRefund,
      );
    }
  }
}
