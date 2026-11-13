import 'package:flutter/material.dart';

import '../../theme/loom_tokens.dart';

/// The surface card used across Lesson Loom.
///
/// Wraps a [Card] (so the standard widget stays in the tree) with the shared
/// loom look: a soft container surface, a hairline border, a large radius,
/// and an optional tap surface.
class LoomCard extends StatelessWidget {
  const LoomCard({
    super.key,
    required this.child,
    this.onTap,
    this.margin = const EdgeInsets.symmetric(vertical: Loom.cardGap),
    this.padding = const EdgeInsets.all(Loom.cardPadding),
  });

  /// The card's content.
  final Widget child;

  /// When set, the whole card becomes tappable.
  final VoidCallback? onTap;

  /// Spacing around the card.
  final EdgeInsetsGeometry margin;

  /// Inner padding of the content.
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(Loom.radiusLarge),
      side: BorderSide(color: scheme.outlineVariant),
    );
    Widget card = Card(
      margin: margin,
      elevation: 0,
      surfaceTintColor: Colors.transparent,
      clipBehavior: Clip.antiAlias,
      shape: shape,
      child: Padding(padding: padding, child: child),
    );
    if (onTap != null) {
      card = InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(Loom.radiusLarge),
        child: card,
      );
    }
    return card;
  }
}
