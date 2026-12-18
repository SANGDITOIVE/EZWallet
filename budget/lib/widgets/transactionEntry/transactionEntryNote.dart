import 'package:budget/colors.dart';
import 'package:budget/database/tables.dart';
import 'package:budget/functions.dart';
import 'package:budget/struct/settings.dart';
import 'package:budget/v2_core/brands/brand_catalog.dart';
import 'package:budget/v2_core/brands/brand_widgets.dart';
import 'package:budget/widgets/openBottomSheet.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

class TransactionEntryNote extends StatelessWidget {
  const TransactionEntryNote({
    required this.transaction,
    required this.iconColor,
    this.padding =
        const EdgeInsetsDirectional.only(start: 5, end: 3, top: 10, bottom: 10),
    super.key,
  });
  final Transaction transaction;
  final Color iconColor;
  final EdgeInsetsDirectional padding;

  @override
  Widget build(BuildContext context) {
    final String? brandId =
        BrandTagCodec.extractBrandIdFromNote(transaction.note);
    final String cleanNote =
        BrandTagCodec.stripBrandTagFromNote(transaction.note);
    if (cleanNote.isEmpty && brandId == null) {
      return SizedBox.shrink();
    }
    final brandItem = BrandCatalogService.instance.byId(brandId);
    final String tooltipText = cleanNote.isNotEmpty
        ? cleanupNoteStringWithURLs(cleanNote)
        : (brandItem?.name ?? brandId ?? '');

    return Tooltip(
      padding:
          EdgeInsetsDirectional.only(start: 15, end: 15, top: 10, bottom: 8),
      margin: EdgeInsetsDirectional.symmetric(horizontal: 15),
      decoration: BoxDecoration(
        borderRadius: BorderRadiusDirectional.circular(10),
        color: getColor(context, "lightDarkAccent"),
        boxShadow: boxShadowCheck(
          [
            BoxShadow(
              color: Theme.of(context).brightness == Brightness.light
                  ? getColor(context, "shadowColorLight").withOpacity(0.12)
                  : getColor(context, "shadowColorLight").withOpacity(0.1),
              blurRadius: 6,
              offset: Offset(0, 4),
              spreadRadius: 4,
            ),
          ],
        ),
      ),
      textStyle: TextStyle(
        color: getColor(context, "black"),
        fontFamily: getResolvedFontFamily(),
        fontFamilyFallback: ['Inter'],
      ),
      triggerMode: TooltipTriggerMode.tap,
      showDuration: getIsFullScreen(context) == false || kIsWeb == false
          ? Duration(milliseconds: 10000)
          : Duration(milliseconds: 100),
      message: tooltipText,
      child: Padding(
        padding: padding,
        child: brandId != null
            ? BrandIconWidget(
                brandId: brandId,
                size: 22,
                borderRadius: 6,
                padding: 2,
              )
            : Icon(
                appStateSettings["outlinedIcons"]
                    ? Icons.sticky_note_2_outlined
                    : Icons.sticky_note_2_rounded,
                size: 22,
                color: iconColor,
              ),
      ),
    );
  }
}
