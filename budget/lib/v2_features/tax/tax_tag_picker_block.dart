import 'package:budget/core/haptics/haptic_service.dart';
import 'package:budget/features/settings/components/settings_tokens.dart';
import 'package:budget/v2_core/localization/v2_locale.dart';
import 'package:budget/v2_features/tax/tax_tag_repository.dart';
import 'package:flutter/material.dart';

/// Compact horizontal pill selector for attaching a Tax / Deduction /
/// Reimbursable tag to a transaction in AddTransactionPage or QuickAddBar.
class TaxTagPickerBlock extends StatelessWidget {
  final TaxTagKind? selected;
  final ValueChanged<TaxTagKind?> onChanged;
  final bool compact;

  const TaxTagPickerBlock({
    super.key,
    required this.selected,
    required this.onChanged,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    final t = SettingsVisualTokens.of(context);
    final bool isVi = isVietnameseLocale(context);

    final chips = SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final tag in TaxTagKind.values) ...[
            if (tag != TaxTagKind.values.first) const SizedBox(width: 8),
            _TaxChip(
              label: tag.label(isVi: isVi),
              selected: selected == tag,
              compact: compact,
              tokens: t,
              onTap: () {
                HapticService.instance.play(Haptic.select);
                onChanged(selected == tag ? null : tag);
              },
            ),
          ],
        ],
      ),
    );

    if (compact) return chips;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Icon(Icons.receipt_long_outlined, size: 15, color: t.textSecondary),
              const SizedBox(width: 6),
              Text(
                isVi ? 'Thẻ thuế & hoàn tiền' : 'Tax & deduction tag',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: t.textSecondary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          chips,
        ],
      ),
    );
  }
}

class _TaxChip extends StatelessWidget {
  final String label;
  final bool selected;
  final bool compact;
  final SettingsVisualTokens tokens;
  final VoidCallback onTap;

  const _TaxChip({
    required this.label,
    required this.selected,
    required this.compact,
    required this.tokens,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final t = tokens;
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        padding: EdgeInsets.symmetric(
          horizontal: compact ? 10 : 12,
          vertical: compact ? 5 : 7,
        ),
        decoration: BoxDecoration(
          color: selected ? t.primaryButtonBg : t.surfaceElevated,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: selected ? Colors.transparent : t.borderSubtle,
            width: 0.75,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: compact ? 11.5 : 12.5,
            fontWeight: FontWeight.w600,
            color: selected ? t.primaryButtonFg : t.textPrimary,
          ),
        ),
      ),
    );
  }
}
