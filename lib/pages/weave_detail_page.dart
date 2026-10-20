import 'package:flutter/material.dart';

import '../models/weave.dart';
import '../services/notification/reminder_overlap.dart';
import '../services/notification/request_permission.dart';
import '../services/weave_store.dart';
import 'weaves_page.dart';

/// Minimal detail view of a single weave.
///
/// Rendered inside the Weaves destination rather than as a pushed route, so
/// the primary navigation bar stays available while the detail is open.
/// Shows the weave title, its current lifecycle status, and each thread with
/// its instruction. Draft weaves offer a Start action that reveals a start
/// form: choosing a start date (default today) and confirming activates the
/// weave, after which the detail shows the weave as Active.
class WeaveDetailPage extends StatefulWidget {
  const WeaveDetailPage({
    super.key,
    required this.store,
    required this.weaveId,
    required this.onBack,
  });

  /// The shared weave store.
  final WeaveStore store;

  /// The id of the weave to display.
  final String weaveId;

  /// Returns the Weaves destination to its list view.
  final VoidCallback onBack;

  @override
  State<WeaveDetailPage> createState() => _WeaveDetailPageState();
}

class _WeaveDetailPageState extends State<WeaveDetailPage> {
  bool _showStartForm = false;
  DateTime _startDate = dateOnly(DateTime.now());

  Future<void> _pickStartDate() async {
    final now = dateOnly(DateTime.now());
    final selected = await showDatePicker(
      context: context,
      initialDate: _startDate,
      firstDate: now.subtract(const Duration(days: 365)),
      lastDate: now.add(const Duration(days: 5 * 365)),
    );
    if (selected == null) return;
    setState(() => _startDate = dateOnly(selected));
  }

  Future<void> _startWeave() async {
    // Ask for the notification permission before the first active weave;
    // a refusal never blocks the start itself.
    await requestNotificationPermissionIfNeeded(widget.store, context);
    if (!mounted) return;
    widget.store.startWeave(widget.weaveId, _startDate);
    // The detail stays in place; hiding the form reveals the weave's new
    // status (Active) read from the store.
    setState(() => _showStartForm = false);
    warnAboutOverlappingReminders(widget.store, context, widget.weaveId);
  }

  List<Widget> _startForm() {
    return [
      const Text('Start date'),
      const SizedBox(height: 8),
      OutlinedButton(
        key: const ValueKey('start-date-field'),
        onPressed: _pickStartDate,
        child: Text(dateKey(_startDate)),
      ),
      const SizedBox(height: 12),
      FilledButton(onPressed: _startWeave, child: const Text('Start Weave')),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final weave = widget.store.weaveById(widget.weaveId);
    if (weave == null) return const SizedBox.shrink();
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Row(
          children: [
            IconButton(
              tooltip: 'Back',
              icon: const Icon(Icons.arrow_back),
              onPressed: widget.onBack,
            ),
            const SizedBox(width: 8),
            Text(
              'Weave Detail',
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ],
        ),
        const SizedBox(height: 8),
        Text(weave.title, style: Theme.of(context).textTheme.headlineSmall),
        const SizedBox(height: 8),
        Text(weaveStatusLabel(weave.status)),
        const SizedBox(height: 16),
        if (weave.status == WeaveStatus.draft) ...[
          if (_showStartForm)
            ..._startForm()
          else
            FilledButton(
              onPressed: () => setState(() => _showStartForm = true),
              child: const Text('Start'),
            ),
          const SizedBox(height: 16),
        ],
        for (final thread in weave.threads)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  thread.title,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                Text(thread.instruction),
                const SizedBox(height: 4),
                if (thread.notifications.isEmpty)
                  Text(
                    'No reminders',
                    style: Theme.of(context).textTheme.bodySmall,
                  )
                else
                  for (final notification in thread.notifications)
                    Text(
                      notification.message.isNotEmpty
                          ? '${notification.timeString} — '
                                '${notification.message}'
                          : notification.timeString,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
              ],
            ),
          ),
      ],
    );
  }
}
