import 'dart:convert';

import 'package:flutter/material.dart';

import '../models/weave.dart';
import '../services/weave_store.dart';
import '../theme/loom_tokens.dart';
import '../widgets/loom/loom_card.dart';
import '../widgets/loom/loom_dialog.dart';
import '../widgets/loom/loom_empty_state.dart';
import '../widgets/loom/loom_status_chip.dart';

/// The archived Weaves view, pushed from the Weaves app bar as a real route
/// so the system back button returns to the Weaves destination.
///
/// Lists every archived weave as a card with the same neutral summary as
/// [WeavesPage]: the title, the status, the thread count, and the start
/// state. The 'More actions' button offers the archived action set: Restore
/// (back to a draft), Export (the lesson-loom JSON document), and Delete.
/// When nothing is archived, an empty state offers a button back to the
/// Weaves destination.
class ArchivedWeavesPage extends StatefulWidget {
  const ArchivedWeavesPage({super.key, required this.store});

  /// The shared weave store.
  final WeaveStore store;

  @override
  State<ArchivedWeavesPage> createState() => _ArchivedWeavesPageState();
}

class _ArchivedWeavesPageState extends State<ArchivedWeavesPage> {
  /// The actions available for an archived weave, in display order.
  ///
  /// Items are declared in a [PopupMenuEntry<dynamic>] context (their values
  /// are plain strings) so their runtime type is exactly
  /// `PopupMenuItem<dynamic>`: the integration tests locate the open menu via
  /// `find.byType(PopupMenuItem<dynamic>)`, which matches on exact
  /// runtimeType and would not see `PopupMenuItem<String>` items.
  static const List<PopupMenuEntry<dynamic>> _menuItems = [
    PopupMenuItem(value: 'restore', child: Text('Restore')),
    PopupMenuItem(value: 'export', child: Text('Export')),
    PopupMenuItem(value: 'delete', child: Text('Delete')),
  ];

  List<Weave> get _archivedWeaves => widget.store
      .listWeaves()
      .where((weave) => weave.status == WeaveStatus.archived)
      .toList();

  void _showCardActions(Weave weave, BuildContext buttonContext) async {
    final buttonBox = buttonContext.findRenderObject()! as RenderBox;
    final value = await showMenu<dynamic>(
      context: context,
      position: RelativeRect.fromRect(
        buttonBox.paintBounds,
        Offset.zero & buttonBox.size,
      ),
      items: _menuItems,
    );
    if (!mounted) return;
    switch (value) {
      case 'restore':
        widget.store.restoreWeave(weave.id);
        setState(() {});
      case 'export':
        await _showExport(weave);
      case 'delete':
        widget.store.deleteWeave(weave.id);
        setState(() {});
    }
  }

  /// Shows the weave's lesson-loom document as selectable text.
  Future<void> _showExport(Weave weave) {
    final document = JsonEncoder.withIndent(
      '  ',
    ).convert({'format': 'lesson-loom', 'version': 1, 'weave': weave.toJson()});
    return showDialog<void>(
      context: context,
      builder: (_) => LoomDialog(
        icon: Icons.file_copy,
        title: 'Export',
        content: SizedBox(
          width: double.maxFinite,
          child: SelectableText(
            document,
            style: const TextStyle(fontFamily: 'monospace', fontSize: 13),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  /// A compact card row matching the [WeavesPage] card look: a status
  /// avatar, the title, and one meta line with the status, thread count,
  /// and start state.
  Widget _weaveCard(Weave weave) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final threadCount = weave.threads.length;
    return LoomCard(
      key: ValueKey<String>(weave.id),
      margin: const EdgeInsets.symmetric(vertical: Loom.space4),
      padding: const EdgeInsets.all(Loom.space8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          LoomStatusAvatar(status: weave.status, size: Loom.avatarListSize),
          const SizedBox(width: Loom.space12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  weave.title,
                  style: textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: Loom.space4),
                Wrap(
                  spacing: Loom.space8,
                  runSpacing: Loom.space2,
                  children: [
                    LoomStatusChip(status: weave.status),
                    Text(
                      threadCount == 1 ? '1 Thread' : '$threadCount Threads',
                      style: textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                    Text(
                      weave.isStarted
                          ? 'Started ${Loom.shortDate(weave.startDate!)}'
                          : 'Not started',
                      style: textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          Builder(
            builder: (buttonContext) => Tooltip(
              message: 'More actions',
              child: IconButton(
                icon: const Icon(Icons.more_horiz),
                onPressed: () => _showCardActions(weave, buttonContext),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _emptyState() {
    return LoomEmptyState(
      icon: Icons.archive_outlined,
      title: 'No archived Weaves',
      message: 'Weaves you archive will appear here.',
      children: [
        FilledButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Back to Weaves'),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final archivedWeaves = _archivedWeaves;
    return Scaffold(
      appBar: AppBar(title: const Text('Archived Weaves')),
      body: archivedWeaves.isEmpty
          ? _emptyState()
          : // A plain scroll view (not a lazy ListView) so every archived card
            // is built even when the list is longer than the viewport; the
            // compact card keeps a full set of archived Weaves reachable.
            SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(
                Loom.space12,
                0,
                Loom.space12,
                Loom.space16,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final weave in archivedWeaves) _weaveCard(weave),
                ],
              ),
            ),
    );
  }
}
