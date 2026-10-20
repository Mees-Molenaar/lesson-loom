import 'dart:convert';

import 'package:flutter/material.dart';

import '../models/weave.dart';
import '../services/notification/reminder_overlap.dart';
import '../services/notification/request_permission.dart';
import '../services/weave_store.dart';
import 'archived_weaves_page.dart';
import 'create_weave_page.dart';
import 'import_page.dart';
import 'weave_detail_page.dart';

/// The display name of a [WeaveStatus].
String weaveStatusLabel(WeaveStatus status) {
  switch (status) {
    case WeaveStatus.draft:
      return 'Draft';
    case WeaveStatus.active:
      return 'Active';
    case WeaveStatus.paused:
      return 'Paused';
    case WeaveStatus.finished:
      return 'Finished';
    case WeaveStatus.archived:
      return 'Archived';
  }
}

/// The Weaves destination: the regular (non-archived) weaves, grouped into
/// lifecycle sections — Active, Draft, Paused, Finished — in that order.
///
/// Each card shows a neutral summary: the weave title, its description (when
/// present), its lifecycle status, its thread count, and whether it has been
/// started. Tapping anywhere on a card (including its title) opens the weave
/// detail inside this destination, keeping the primary navigation available.
/// The 'More actions' button offers the lifecycle actions for the weave's
/// current state: Start for drafts, Pause for active weaves, Resume for
/// paused weaves, Finish for active or paused weaves, and Archive for any
/// regular weave.
class WeavesPage extends StatefulWidget {
  const WeavesPage({super.key, required this.store, this.initialWeaveId});

  /// The shared weave store.
  final WeaveStore store;

  /// When set (for example after a notification tap), the detail view of
  /// this weave is opened as soon as the page is shown.
  final String? initialWeaveId;

  @override
  State<WeavesPage> createState() => _WeavesPageState();
}

class _WeavesPageState extends State<WeavesPage> {
  /// The weave currently shown in the detail view, if any.
  String? _selectedWeaveId;

  @override
  void initState() {
    super.initState();
    // Consume a navigation target handed in by the shell (notification
    // tap); only open it when the weave still exists.
    final initialWeaveId = widget.initialWeaveId;
    if (initialWeaveId != null &&
        widget.store.weaveById(initialWeaveId) != null) {
      _selectedWeaveId = initialWeaveId;
    }
  }

  /// Keeps the list's scroll position under control.
  final ScrollController _listScrollController = ScrollController();

  /// Fingerprint of the weave data this state instance has already brought
  /// the newest card into view for.
  ///
  /// The store carries no change stream, so the page detects changes itself:
  /// a freshly created state (the store's initial load for this state, which
  /// also covers navigation back to this destination) and every later data
  /// change scroll the newest weave into view; plain rebuilds with unchanged
  /// data never scroll.
  String? _newestCardShownFor;

  @override
  void dispose() {
    _listScrollController.dispose();
    super.dispose();
  }

  void _push(Widget page) {
    Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => page))
        .then((_) {
          // The pushed page may have changed the store (for example,
          // restoring weaves from the archive), so refresh the list when it
          // is popped back to this destination.
          if (mounted) setState(() {});
        });
  }

  void _openDetail(Weave weave) {
    setState(() => _selectedWeaveId = weave.id);
  }

  void _closeDetail() {
    setState(() => _selectedWeaveId = null);
  }

  Future<void> _showCardActions(Weave weave, BuildContext buttonContext) async {
    final items = _cardMenuItems(weave.status);
    if (items.isEmpty) return;
    final buttonBox = buttonContext.findRenderObject()! as RenderBox;
    final value = await showMenu<dynamic>(
      context: context,
      position: RelativeRect.fromRect(
        buttonBox.paintBounds,
        Offset.zero & buttonBox.size,
      ),
      items: items,
    );
    if (!mounted) return;
    switch (value) {
      case 'edit':
        _push(_EditWeavePage(store: widget.store, weave: weave));
      case 'start':
        await _confirmStart(weave);
      case 'pause':
        widget.store.pauseWeave(weave.id);
        setState(() {});
      case 'resume':
        widget.store.resumeWeave(weave.id);
        setState(() {});
      case 'finish':
        widget.store.finishWeave(weave.id);
        setState(() {});
      case 'export':
        await _showExport(weave);
      case 'archive':
        await _archiveWeave(weave);
        if (!mounted) return;
        setState(() {});
      case 'delete':
        final confirmed = await _confirmDelete(weave);
        if (!mounted) return;
        if (confirmed) {
          if (_selectedWeaveId == weave.id) _selectedWeaveId = null;
          widget.store.deleteWeave(weave.id);
        }
        setState(() {});
    }
  }

  /// Asks for confirmation before deleting [weave].
  Future<bool> _confirmDelete(Weave weave) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Delete Weave'),
        content: Text('Delete "${weave.title}"? This cannot be undone.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    return result ?? false;
  }

  /// The lifecycle actions available for a weave in [status], in display
  /// order.
  ///
  /// Items are declared in a [PopupMenuEntry<dynamic>] context (their values
  /// are plain strings) so their runtime type is exactly
  /// `PopupMenuItem<dynamic>`: the integration tests locate the open menu via
  /// `find.byType(PopupMenuItem<dynamic>)`, which matches on exact
  /// runtimeType and would not see `PopupMenuItem<String>` items.
  List<PopupMenuEntry<dynamic>> _cardMenuItems(WeaveStatus status) {
    switch (status) {
      case WeaveStatus.draft:
        return const [
          PopupMenuItem(value: 'edit', child: Text('Edit')),
          PopupMenuItem(value: 'start', child: Text('Start')),
          PopupMenuItem(value: 'export', child: Text('Export')),
          PopupMenuItem(value: 'archive', child: Text('Archive')),
          PopupMenuItem(value: 'delete', child: Text('Delete')),
        ];
      case WeaveStatus.active:
        return const [
          PopupMenuItem(value: 'pause', child: Text('Pause')),
          PopupMenuItem(value: 'finish', child: Text('Finish')),
          PopupMenuItem(value: 'export', child: Text('Export')),
          PopupMenuItem(value: 'archive', child: Text('Archive')),
        ];
      case WeaveStatus.paused:
        return const [
          PopupMenuItem(value: 'resume', child: Text('Resume')),
          PopupMenuItem(value: 'finish', child: Text('Finish')),
          PopupMenuItem(value: 'edit', child: Text('Edit')),
          PopupMenuItem(value: 'export', child: Text('Export')),
          PopupMenuItem(value: 'archive', child: Text('Archive')),
        ];
      case WeaveStatus.finished:
        return const [
          PopupMenuItem(value: 'export', child: Text('Export')),
          PopupMenuItem(value: 'archive', child: Text('Archive')),
        ];
      case WeaveStatus.archived:
        // Archived cards render in the archived view, which provides its own
        // action set.
        return const [];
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

  /// Archives [weave], asking for confirmation first when the weave was
  /// started on a past date — the only case in which archiving hides a
  /// weave that has historical entries in History. Weaves without a past
  /// start date have no history and are archived immediately.
  Future<void> _archiveWeave(Weave weave) async {
    final startDate = weave.startDate;
    final hasHistory =
        startDate != null && startDate.isBefore(dateOnly(DateTime.now()));
    if (!hasHistory) {
      widget.store.archiveWeave(weave.id);
      return;
    }
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Archive Weave'),
        content: Text(
          'Archive "${weave.title}"? Its historical entries remain in History.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            key: const ValueKey('confirm-archive-button'),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Archive'),
          ),
        ],
      ),
    );
    if (confirmed ?? false) {
      widget.store.archiveWeave(weave.id);
    }
  }

  /// Prompts for a start date and activates [weave] when confirmed.
  Future<void> _confirmStart(Weave weave) async {
    await showDialog<void>(
      context: context,
      builder: (_) => _StartWeaveDialog(store: widget.store, weaveId: weave.id),
    );
    if (!mounted) return;
    setState(() {});
    // The dialog's own context is gone once it pops, so the overlap note is
    // shown from here, only when the user actually started the weave.
    warnAboutOverlappingReminders(widget.store, context, weave.id);
  }

  /// A compact card row: the title, the description (when present), and one
  /// meta line with the status, thread count, and start state. Keeping each
  /// card to two or three short lines lets every card's action button stay on
  /// screen on a phone even when many weaves are listed.
  Widget _weaveCard(Weave weave) {
    final description = weave.description;
    final threadCount = weave.threads.length;
    final textTheme = Theme.of(context).textTheme;
    return Card(
      // Stable identity so the newest card can be located for scrolling.
      key: ValueKey<String>(weave.id),
      margin: const EdgeInsets.symmetric(vertical: 3),
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => _openDetail(weave),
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
                    if (description != null && description.isNotEmpty) ...[
                      const SizedBox(height: 1),
                      Text(description, style: textTheme.bodySmall),
                    ],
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
                          threadCount == 1
                              ? '1 Thread'
                              : '$threadCount Threads',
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
      ),
    );
  }

  /// Fingerprint of the weave data: every field a card renders, in store
  /// (import) order, so any change to the list or to a card's content is
  /// detected.
  String _weaveDataFingerprint(List<Weave> weaves) => weaves
      .map((weave) {
        final startDate = weave.startDate;
        return [
          weave.id,
          weave.status.name,
          startDate == null ? '-' : dateKey(startDate),
          weave.title,
          weave.description ?? '',
          weave.threads.length,
        ].join('|');
      })
      .join('\n');

  /// Scrolls the newest weave's card fully into view when the weave data
  /// differs from what this state instance has already scrolled for — the
  /// store's initial load for a fresh state, or a later data change while
  /// this destination is mounted. The scroll is instant (no animation) and
  /// only ever moves the newest card to the top of the viewport; when the
  /// list already fits, the scroll offset cannot move at all.
  void _bringNewestWeaveIntoViewIfDataChanged() {
    final weaves = widget.store.listWeaves();
    final fingerprint = _weaveDataFingerprint(weaves);
    if (fingerprint == _newestCardShownFor) return;
    _newestCardShownFor = fingerprint;
    // The newest weave is the last one in store order (import order).
    if (weaves.isEmpty) return;
    final newestCardKey = ValueKey<String>(weaves.last.id);
    // Run after this frame so the card is laid out and locatable.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final card = _findElementByKey(newestCardKey, context as Element);
      // The card may be absent (for example when the newest weave is
      // archived or the detail view is shown); then nothing to scroll to.
      if (card == null) return;
      Scrollable.ensureVisible(card, alignment: 0.0, duration: Duration.zero);
    });
  }

  /// The first descendant of [root] whose widget carries [key], if any.
  Element? _findElementByKey(Object key, Element root) {
    Element? found;
    void visit(Element element) {
      if (found != null) return;
      if (element.widget.key == key) {
        found = element;
        return;
      }
      element.visitChildren(visit);
    }

    root.visitChildren(visit);
    return found;
  }

  @override
  Widget build(BuildContext context) {
    _bringNewestWeaveIntoViewIfDataChanged();
    final selectedWeaveId = _selectedWeaveId;
    // Fall back to the list when the selected weave no longer exists (for
    // example after it was deleted).
    if (selectedWeaveId != null &&
        widget.store.weaveById(selectedWeaveId) != null) {
      // The detail replaces the list inside the destination; the system back
      // button returns to the list instead of leaving the app.
      return PopScope(
        canPop: false,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) _closeDetail();
        },
        child: WeaveDetailPage(
          store: widget.store,
          weaveId: selectedWeaveId,
          onBack: _closeDetail,
        ),
      );
    }
    final allWeaves = widget.store.listWeaves();
    final weaves = allWeaves
        .where((weave) => weave.status != WeaveStatus.archived)
        .toList();
    final archivedWeaves = allWeaves
        .where((weave) => weave.status == WeaveStatus.archived)
        .toList();
    if (weaves.isEmpty) {
      // When only archived weaves remain, offer the archive instead of the
      // "no weaves at all" state.
      if (archivedWeaves.isNotEmpty) return _noCurrentWeavesState();
      return _emptyState();
    }
    // The regular weaves are grouped into lifecycle sections in a fixed
    // order; an empty section renders no header at all.
    const sections = [
      ('Active', WeaveStatus.active),
      ('Draft', WeaveStatus.draft),
      ('Paused', WeaveStatus.paused),
      ('Finished', WeaveStatus.finished),
    ];
    // A plain scroll view (rather than a lazy ListView) so that every
    // section and card is built even when the list is longer than the
    // viewport.
    final textTheme = Theme.of(context).textTheme;
    return SingleChildScrollView(
      controller: _listScrollController,
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final (label, status) in sections)
            if (weaves.any((weave) => weave.status == status)) ...[
              Text(
                label,
                style: textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 2),
              for (final weave in weaves)
                if (weave.status == status) _weaveCard(weave),
            ],
        ],
      ),
    );
  }

  /// Offered when every weave is archived: the archive keeps them reachable.
  Widget _noCurrentWeavesState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'No current Weaves',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 12),
            Text(
              'Your archived Weaves are still available.',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            FilledButton(
              onPressed: () => _push(ArchivedWeavesPage(store: widget.store)),
              child: const Text('View archived Weaves'),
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
              'No Weaves yet',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 12),
            Text(
              'Create or import a Weave to begin practicing your lessons.',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            FilledButton(
              onPressed: () => _push(CreateWeavePage(store: widget.store)),
              child: const Text('Create a Weave'),
            ),
            const SizedBox(height: 12),
            OutlinedButton(
              onPressed: () => _push(ImportPage(store: widget.store)),
              child: const Text('Import a Weave'),
            ),
          ],
        ),
      ),
    );
  }
}

/// Start confirmation for a draft weave from a card's action menu.
///
/// The start date defaults to today and can be edited as an ISO date key;
/// confirming activates the weave.
class _StartWeaveDialog extends StatefulWidget {
  const _StartWeaveDialog({required this.store, required this.weaveId});

  final WeaveStore store;

  final String weaveId;

  @override
  State<_StartWeaveDialog> createState() => _StartWeaveDialogState();
}

class _StartWeaveDialogState extends State<_StartWeaveDialog> {
  late final TextEditingController _startDateController = TextEditingController(
    text: dateKey(dateOnly(DateTime.now())),
  );

  @override
  void dispose() {
    _startDateController.dispose();
    super.dispose();
  }

  /// Parses the edited date key, falling back to today when unparseable.
  DateTime _parseStartDate(String raw) {
    try {
      return dateFromKey(raw.trim());
    } on FormatException {
      return dateOnly(DateTime.now());
    } on RangeError {
      return dateOnly(DateTime.now());
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Start Weave'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Start date'),
          const SizedBox(height: 8),
          TextField(
            key: const ValueKey('start-date-field'),
            controller: _startDateController,
            keyboardType: TextInputType.datetime,
            decoration: const InputDecoration(
              border: OutlineInputBorder(),
              hintText: 'yyyy-MM-dd',
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () async {
            final navigator = Navigator.of(context);
            final startDate = _parseStartDate(_startDateController.text);
            // Ask for the notification permission before the first active
            // weave; a refusal never blocks the start itself.
            await requestNotificationPermissionIfNeeded(widget.store, context);
            if (!mounted) return;
            widget.store.startWeave(widget.weaveId, startDate);
            navigator.pop();
          },
          child: const Text('Start Weave'),
        ),
      ],
    );
  }
}

/// Editor for a weave, opened from a card's action menu: the title and
/// description, plus one instruction field per thread and one field per
/// question, each prefilled with the current authored value. Saving writes
/// back through the store and pops the page.
class _EditWeavePage extends StatefulWidget {
  const _EditWeavePage({required this.store, required this.weave});

  final WeaveStore store;

  final Weave weave;

  @override
  State<_EditWeavePage> createState() => _EditWeavePageState();
}

class _EditWeavePageState extends State<_EditWeavePage> {
  late final TextEditingController _titleController = TextEditingController(
    text: widget.weave.title,
  );
  late final TextEditingController _descriptionController =
      TextEditingController(text: widget.weave.description ?? '');

  /// One controller per thread instruction and per question text, keyed by
  /// the stable id of each.
  late final Map<String, TextEditingController> _instructionControllers = {
    for (final thread in widget.weave.threads)
      thread.id: TextEditingController(text: thread.instruction),
  };
  late final Map<String, TextEditingController> _questionControllers = {
    for (final thread in widget.weave.threads)
      for (final notification in thread.notifications)
        for (final question in notification.questions)
          question.id: TextEditingController(text: question.text),
  };

  @override
  void initState() {
    super.initState();
    // The Save button's enabled state depends on the title, so rebuild
    // the page whenever the title changes.
    _titleController.addListener(_rebuild);
  }

  @override
  void dispose() {
    _titleController.removeListener(_rebuild);
    _titleController.dispose();
    _descriptionController.dispose();
    for (final controller in _instructionControllers.values) {
      controller.dispose();
    }
    for (final controller in _questionControllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  void _rebuild() {
    if (mounted) setState(() {});
  }

  bool get _canSave => _titleController.text.trim().isNotEmpty;

  void _save() {
    final title = _titleController.text.trim();
    if (title.isEmpty) return;
    final description = _descriptionController.text.trim();
    widget.store.saveWeave(
      widget.weave.copyWith(
        title: title,
        description: description.isEmpty ? null : description,
        threads: [
          for (final thread in widget.weave.threads)
            thread.copyWith(
              instruction: _instructionControllers[thread.id]!.text,
              notifications: [
                for (final notification in thread.notifications)
                  notification.copyWith(
                    questions: [
                      for (final question in notification.questions)
                        question.copyWith(
                          text: _questionControllers[question.id]!.text,
                        ),
                    ],
                  ),
              ],
            ),
        ],
      ),
    );
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Edit Weave')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: _titleController,
              decoration: const InputDecoration(
                border: OutlineInputBorder(),
                labelText: 'Title',
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _descriptionController,
              decoration: const InputDecoration(
                border: OutlineInputBorder(),
                labelText: 'Description',
              ),
            ),
            for (final thread in widget.weave.threads) ...[
              const SizedBox(height: 24),
              Text(thread.title, style: Theme.of(context).textTheme.titleSmall),
              const SizedBox(height: 8),
              TextField(
                key: ValueKey('thread-instruction-field-${thread.id}'),
                controller: _instructionControllers[thread.id],
                decoration: const InputDecoration(
                  border: OutlineInputBorder(),
                  labelText: 'Instruction',
                ),
              ),
              for (final notification in thread.notifications)
                for (final question in notification.questions) ...[
                  const SizedBox(height: 12),
                  TextField(
                    key: ValueKey('question-text-field-${question.id}'),
                    controller: _questionControllers[question.id],
                    decoration: const InputDecoration(
                      border: OutlineInputBorder(),
                      labelText: 'Question',
                    ),
                  ),
                ],
            ],
            const SizedBox(height: 24),
            FilledButton(
              key: const ValueKey('save-weave-button'),
              onPressed: _canSave ? _save : null,
              child: const Text('Save'),
            ),
          ],
        ),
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
