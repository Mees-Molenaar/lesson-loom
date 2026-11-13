import 'package:flutter/material.dart';

import '../../theme/loom_tokens.dart';

/// A small pill showing one reminder time of day, e.g. '08:00'.
class LoomTimeChip extends StatelessWidget {
  const LoomTimeChip({super.key, required this.time});

  /// The time string to show, e.g. '08:00'.
  final String time;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: Loom.space10,
        vertical: Loom.space4,
      ),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(Loom.radiusPill),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.schedule,
            size: Loom.metadataIconSize,
            color: scheme.onSurfaceVariant,
          ),
          const SizedBox(width: Loom.space4),
          Text(
            time,
            style: textTheme.labelMedium?.copyWith(
              color: scheme.onSurfaceVariant,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
