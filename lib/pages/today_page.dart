import 'package:flutter/material.dart';

import '../models/weave.dart';
import '../services/weave_store.dart';
import 'create_weave_page.dart';
import 'import_page.dart';

/// The primary destination: what is scheduled to practice today.
///
/// Shows one of four states:
/// * no weaves at all — a welcome message with prominent create/import
///   buttons;
/// * weaves exist but none is active — a 'View Weaves' shortcut;
/// * at least one active weave occurs today — one card per such weave;
/// * active weaves exist but nothing occurs today — a neutral note.
class TodayPage extends StatefulWidget {
  const TodayPage({super.key, required this.store, required this.onNavigate});

  final WeaveStore store;

  /// Selects a primary destination by index (0 Today, 1 Weaves, 2 History).
  final ValueChanged<int> onNavigate;

  @override
  State<TodayPage> createState() => _TodayPageState();
}

class _TodayPageState extends State<TodayPage> {
  Future<void> _push(Widget page) async {
    await Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => page));
    // Create and import mutate the shared store without notifying listeners,
    // so refresh Today after either route returns.
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final weaves = widget.store.listWeaves();
    final today = dateOnly(DateTime.now());
    final scheduledToday = <(Weave, List<Thread>)>[
      for (final weave in weaves)
        if (weave.status == WeaveStatus.active)
          (weave, widget.store.threadsOnDate(weave, today)),
    ].where((entry) => entry.$2.isNotEmpty).toList();
    final hasActive = weaves.any((weave) => weave.status == WeaveStatus.active);

    // The shared app shell provides the app bar and its 'Add Weave' action;
    // this page only contributes its body.
    return weaves.isEmpty
        ? _welcomeState()
        : !hasActive
        ? _noActiveState()
        : scheduledToday.isEmpty
        ? _nothingScheduledState()
        : _scheduledState(scheduledToday);
  }

  Widget _welcomeState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Welcome to Lesson Loom',
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 12),
            Text(
              'Turn lessons into deliberate practice through timely reminders '
              'and thoughtful reflection.',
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

  Widget _noActiveState() {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            'No active Weaves',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 12),
          TextButton(
            onPressed: () => widget.onNavigate(1),
            child: const Text('View Weaves'),
          ),
        ],
      ),
    );
  }

  Widget _nothingScheduledState() {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            'Nothing is scheduled today',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 8),
          const Text('There are no practices on your schedule for today.'),
        ],
      ),
    );
  }

  Widget _scheduledState(List<(Weave, List<Thread>)> scheduledToday) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        for (final (weave, threads) in scheduledToday)
          Card(
            margin: const EdgeInsets.symmetric(vertical: 6),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    weave.title,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 8),
                  for (final thread in threads)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(thread.title),
                          if (thread.notifications.isNotEmpty)
                            Text(
                              thread.notifications
                                  .map(
                                    (notification) => notification.timeString,
                                  )
                                  .join(', '),
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
