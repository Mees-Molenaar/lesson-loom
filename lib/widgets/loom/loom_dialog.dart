import 'package:flutter/material.dart';

/// The shared dialog shell: an [AlertDialog] with an optional leading icon.
///
/// Pages keep building their own content and actions; this only guarantees
/// every dialog has the same loom shape, icon alignment, and typography.
class LoomDialog extends StatelessWidget {
  const LoomDialog({
    super.key,
    this.icon,
    required this.title,
    this.content,
    this.actions = const [],
  });

  /// An optional icon shown above the title.
  final IconData? icon;

  /// The dialog title.
  final String title;

  /// The dialog body.
  final Widget? content;

  /// The action buttons along the bottom edge.
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      icon: icon == null ? null : Icon(icon, size: 32),
      title: Text(title),
      content: content,
      actions: actions,
    );
  }
}
