import 'package:flutter/material.dart';

import '../../models/weave.dart';
import '../../theme/loom_status.dart';
import '../../theme/loom_tokens.dart';

/// A circular avatar carrying a weave status icon on its tone.
class LoomStatusAvatar extends StatelessWidget {
  const LoomStatusAvatar({
    super.key,
    required this.status,
    this.size = Loom.avatarSize,
  });

  /// The status whose icon and tone are shown.
  final WeaveStatus status;

  /// Diameter of the avatar in logical pixels.
  final double size;

  @override
  Widget build(BuildContext context) {
    final tone = status.tone(Theme.of(context).colorScheme);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: tone.container, shape: BoxShape.circle),
      child: Icon(status.icon, size: size * 0.52, color: tone.onContainer),
    );
  }
}

/// A small pill chip with a dot and a label, colored by a [LoomTone].
class LoomToneChip extends StatelessWidget {
  const LoomToneChip({
    super.key,
    required this.tone,
    required this.label,
    this.icon,
  });

  /// The tone (background, accent, label color) of the chip.
  final LoomTone tone;

  /// The chip's label.
  final String label;

  /// When set, an icon is shown before the label instead of a color dot, so
  /// the state carries a signal beyond color alone.
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: Loom.space10,
        vertical: Loom.space4,
      ),
      decoration: BoxDecoration(
        color: tone.container,
        borderRadius: BorderRadius.circular(Loom.radiusPill),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null)
            Icon(icon, size: Loom.metadataIconSize, color: tone.onContainer)
          else
            Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(
                color: tone.color,
                shape: BoxShape.circle,
              ),
            ),
          const SizedBox(width: Loom.space6),
          Text(
            label,
            style: textTheme.labelMedium?.copyWith(color: tone.onContainer),
          ),
        ],
      ),
    );
  }
}

/// A [LoomToneChip] carrying a weave's lifecycle status and its label.
class LoomStatusChip extends StatelessWidget {
  const LoomStatusChip({super.key, required this.status});

  /// The status to display.
  final WeaveStatus status;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return LoomToneChip(
      tone: status.tone(scheme),
      label: weaveStatusLabel(status),
    );
  }
}
