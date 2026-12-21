// Path: lib/core/layout/page_header.dart
import 'package:budget/core/layout/nav_tokens.dart';
import 'package:budget/core/layout/window_size_class.dart';
import 'package:budget/core/theme/pro_tokens.dart';
import 'package:flutter/material.dart';

/// Unified left-aligned page header for tablet windows (T8), ensuring
/// consistent title alignment, back button placement, and action spacing
/// across screens.
class PageHeader extends StatelessWidget {
  const PageHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.onBack,
    this.actions = const <Widget>[],
  });

  final String title;
  final String? subtitle;
  final VoidCallback? onBack;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final ProTokens? pro = context.maybePro;
    final ThemeData theme = Theme.of(context);
    final bool isExpanded =
        context.windowSizeClass == WindowSizeClass.expanded;

    final Color titleColor = pro?.textPrimary ?? theme.colorScheme.onSurface;
    final Color subtitleColor =
        pro?.textSecondary ?? theme.colorScheme.onSurfaceVariant;
    final double titleSize = isExpanded
        ? NavTokens.pageHeaderTitleSizeExpanded
        : NavTokens.pageHeaderTitleSizeMedium;

    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: NavTokens.pageHeaderHeight),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: <Widget>[
          if (onBack != null) ...<Widget>[
            IconButton(
              onPressed: onBack,
              constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
              icon: Icon(Icons.arrow_back_rounded, color: titleColor),
            ),
            const SizedBox(width: 4),
          ],
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: titleSize,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.3,
                    color: titleColor,
                  ),
                ),
                if (subtitle != null && subtitle!.isNotEmpty) ...<Widget>[
                  const SizedBox(height: 2),
                  Text(
                    subtitle!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      color: subtitleColor,
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (actions.isNotEmpty) ...<Widget>[
            const SizedBox(width: 12),
            Row(mainAxisSize: MainAxisSize.min, children: actions),
          ],
        ],
      ),
    );
  }
}
