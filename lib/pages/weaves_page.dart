import 'dart:convert';

import 'package:flutter/material.dart';

import '../models/weave.dart';
import '../services/notification/reminder_overlap.dart';
import '../services/notification/request_permission.dart';
import '../services/weave_store.dart';
import '../theme/loom_tokens.dart';
import '../widgets/loom/loom_card.dart';
import '../widgets/loom/loom_dialog.dart';
import '../widgets/loom/loom_empty_state.dart';
import '../widgets/loom/loom_section_header.dart';
import '../widgets/loom/loom_status_chip.dart';
import 'archived_weaves_page.dart';
import 'create_weave_page.dart';
import 'import_page.dart';
import 'weave_detail_page.dart';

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

  /// The ids of the weaves this state instance has already accounted for.
  ///
  /// The store carries no change stream, so the page detects additions
  /// itself. Only a weave that has not been seen before (created or imported
  /// while this destination is open) is scrolled into view; the initial load
  /// of pre-existing weaves and later status changes (start, pause, archive)
  /// never scroll, so the cards above the newest stay reachable.
  Set<String>? _seenWeaveIds;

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
      builder: (_) => LoomDialog(
        icon: Icons.delete_outline,
        title: 'Delete Weave',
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
      builder: (_) => LoomDialog(
        icon: Icons.archive_outlined,
        title: 'Archive Weave',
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

  /// A compact card: a status avatar, the title, the description (when
  /// present), and one meta line with the status, thread count, and start
  /// state. Keeping each card to a few short lines lets every card's action
  /// button stay on screen on a phone even when many weaves are listed.
  Widget _weaveCard(Weave weave) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final description = weave.description;
    final threadCount = weave.threads.length;
    return LoomCard(
      // Stable identity so the newest card can be located for scrolling.
      key: ValueKey<String>(weave.id),
      margin: const EdgeInsets.symmetric(vertical: Loom.space4),
      padding: const EdgeInsets.all(Loom.space8),
      onTap: () => _openDetail(weave),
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
                if (description != null && description.isNotEmpty) ...[
                  const SizedBox(height: Loom.space2),
                  Text(
                    description,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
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

  /// Brings a newly added weave's card into view.
  ///
  /// The store carries no change stream, so the page compares the set of weave
  /// ids against what it has already seen. Only a weave that has not been seen
  /// before (created or imported while this destination is open) is scrolled
  /// into view; the initial load of pre-existing weaves and later status
  /// changes (start, pause, archive) never scroll, so the cards above the
  /// newest stay reachable. The scroll is instant and aligns the newest card
  /// to the bottom of the viewport with the minimum scroll needed.
  void _bringNewestWeaveIntoViewIfDataChanged() {
    final weaves = widget.store.listWeaves();
    final ids = weaves.map((weave) => weave.id).toSet();
    final seen = _seenWeaveIds;
    _seenWeaveIds = ids;
    // First build for this state instance: the weaves are pre-existing (the
    // store's initial load), so leave the list where it is.
    if (seen == null) return;
    // No new weave appeared (only status or content changed): no scroll.
    if (ids.difference(seen).isEmpty) return;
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
      Scrollable.ensureVisible(card, alignment: 1.0, duration: Duration.zero);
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
    final visibleSections = [
      for (final (label, status) in sections)
        (label, weaves.where((weave) => weave.status == status).toList()),
    ].where((section) => section.$2.isNotEmpty).toList();
    // A plain scroll view (rather than a lazy ListView) so that every
    // section and card is built even when the list is longer than the
    // viewport.
    return SingleChildScrollView(
      controller: _listScrollController,
      padding: const EdgeInsets.fromLTRB(
        Loom.space12,
        0,
        Loom.space12,
        Loom.space16,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (var index = 0; index < visibleSections.length; index++) ...[
            LoomSectionHeader(
              label: visibleSections[index].$1,
              count: visibleSections[index].$2.length,
              padding: EdgeInsets.fromLTRB(
                0,
                index == 0 ? Loom.space4 : Loom.space12,
                0,
                Loom.space4,
              ),
            ),
            for (final weave in visibleSections[index].$2) _weaveCard(weave),
          ],
        ],
      ),
    );
  }

  /// Offered when every weave is archived: the archive keeps them reachable.
  Widget _noCurrentWeavesState() {
    return LoomEmptyState(
      icon: Icons.archive_outlined,
      title: 'No current Weaves',
      message: 'Your archived Weaves are still available.',
      children: [
        FilledButton(
          onPressed: () => _push(ArchivedWeavesPage(store: widget.store)),
          child: const Text('View archived Weaves'),
        ),
      ],
    );
  }

  Widget _emptyState() {
    return LoomEmptyState(
      icon: Icons.grid_on,
      title: 'No Weaves yet',
      message: 'Create or import a Weave to begin practicing your lessons.',
      children: [
        FilledButton(
          onPressed: () => _push(CreateWeavePage(store: widget.store)),
          child: const Text('Create a Weave'),
        ),
        const SizedBox(height: Loom.space12),
        OutlinedButton(
          onPressed: () => _push(ImportPage(store: widget.store)),
          child: const Text('Import a Weave'),
        ),
      ],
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
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    return LoomDialog(
      icon: Icons.play_circle_outline,
      title: 'Start Weave',
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Start date',
            style: textTheme.labelLarge?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: Loom.space8),
          TextField(
            key: const ValueKey('start-date-field'),
            controller: _startDateController,
            keyboardType: TextInputType.datetime,
            decoration: const InputDecoration(hintText: 'yyyy-MM-dd'),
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
              decoration: const InputDecoration(labelText: 'Title'),
            ),
            const SizedBox(height: Loom.space12),
            TextField(
              controller: _descriptionController,
              decoration: const InputDecoration(labelText: 'Description'),
            ),
            for (final thread in widget.weave.threads) ...[
              LoomSectionHeader(
                label: thread.title,
                padding: const EdgeInsets.fromLTRB(
                  0,
                  Loom.space20,
                  0,
                  Loom.space8,
                ),
              ),
              TextField(
                key: ValueKey('thread-instruction-field-${thread.id}'),
                controller: _instructionControllers[thread.id],
                decoration: const InputDecoration(labelText: 'Instruction'),
              ),
              for (final notification in thread.notifications)
                for (final question in notification.questions) ...[
                  const SizedBox(height: Loom.space12),
                  TextField(
                    key: ValueKey('question-text-field-${question.id}'),
                    controller: _questionControllers[question.id],
                    decoration: const InputDecoration(labelText: 'Question'),
                  ),
                ],
            ],
            const SizedBox(height: Loom.space24),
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
