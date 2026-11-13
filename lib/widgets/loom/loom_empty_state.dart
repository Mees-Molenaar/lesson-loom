import 'package:flutter/material.dart';

import '../../theme/loom_tokens.dart';

/// The shared empty-state layout: a soft icon plate, a title, an optional
/// message, and optional action widgets.
class LoomEmptyState extends StatelessWidget {
  const LoomEmptyState({
    super.key,
    required this.icon,
    required this.title,
    this.message,
    this.children = const [],
  });

  /// The icon shown on the plate.
  final IconData icon;

  /// The main line, e.g. 'No Weaves yet'.
  final String title;

  /// A short supporting sentence, when useful.
  final String? message;

  /// Action widgets (buttons) rendered below the message.
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(Loom.space32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: Loom.emptyStatePlate,
              height: Loom.emptyStatePlate,
              decoration: BoxDecoration(
                color: scheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(22),
              ),
              child: Icon(
                icon,
                size: Loom.emptyStateIcon,
                color: scheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: Loom.space20),
            Text(
              title,
              textAlign: TextAlign.center,
              style: textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            if (message != null) ...[
              const SizedBox(height: Loom.space8),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 320),
                child: Text(
                  message!,
                  textAlign: TextAlign.center,
                  style: textTheme.bodyMedium?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ),
            ],
            if (children.isNotEmpty) ...[
              const SizedBox(height: Loom.space24),
              Column(children: children),
            ],
          ],
        ),
      ),
    );
  }
}
