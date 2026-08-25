import 'dart:convert';

import 'package:flutter/material.dart';

import '../models/weave.dart';
import '../services/weave_store.dart';
import 'weaves_page.dart';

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
      builder: (_) => AlertDialog(
        title: const Text('Export'),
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

  /// A compact card row matching the [WeavesPage] card look: the title and
  /// one meta line with the status, thread count, and start state.
  Widget _weaveCard(Weave weave) {
    final threadCount = weave.threads.length;
    final textTheme = Theme.of(context).textTheme;
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 3),
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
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
                  const SizedBox(height: 2),
                  Row(
                    children: [
                      Text(
                        weaveStatusLabel(weave.status),
                        style: textTheme.bodySmall?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        threadCount == 1 ? '1 Thread' : '$threadCount Threads',
                        style: textTheme.bodySmall,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        weave.isStarted
                            ? 'Started ${_formatStartDate(weave.startDate!)}'
                            : 'Not started',
                        style: textTheme.bodySmall,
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
      ),
    );
  }

  Widget _emptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'No archived Weaves',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 12),
            Text(
              'Weaves you archive will appear here.',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Back to Weaves'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final archivedWeaves = _archivedWeaves;
    return Scaffold(
      appBar: AppBar(title: const Text('Archived Weaves')),
      body: archivedWeaves.isEmpty
          ? _emptyState()
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
              children: [for (final weave in archivedWeaves) _weaveCard(weave)],
            ),
    );
  }
}

/// Formats [date] as a short neutral date (e.g. 'Jan 15, 2025') for the
/// card's start-state line.
String _formatStartDate(DateTime date) {
  const months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];
  return '${months[date.month - 1]} ${date.day}, ${date.year}';
}
