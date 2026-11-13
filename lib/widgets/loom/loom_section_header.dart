import 'package:flutter/material.dart';

import '../../theme/loom_tokens.dart';

/// A list section header: a small-caps-ish label with an optional count
/// pill, used to group cards (lifecycle sections, days in History, ...).
class LoomSectionHeader extends StatelessWidget {
  const LoomSectionHeader({
    super.key,
    required this.label,
    this.count,
    this.padding = const EdgeInsets.fromLTRB(
      0,
      Loom.sectionTopGap,
      0,
      Loom.space8,
    ),
  });

  /// The section label, e.g. 'Active' or a formatted day.
  final String label;

  /// An optional item count shown as a small pill next to the label.
  final int? count;

  /// Spacing around the header.
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: padding,
      child: Row(
        children: [
          Flexible(
            child: Text(
              label,
              overflow: TextOverflow.ellipsis,
              style: textTheme.labelLarge?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
          ),
          if (count != null) ...[
            const SizedBox(width: Loom.space8),
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: Loom.space8,
                vertical: 1,
              ),
              decoration: BoxDecoration(
                color: scheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(Loom.radiusPill),
              ),
              child: Text(
                '$count',
                style: textTheme.labelSmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
