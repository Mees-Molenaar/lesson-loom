import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../blocs/weave_book_bloc.dart';
import '../models/date_util.dart';
import '../models/weave.dart';
import '../services/notification/reminder_overlap.dart';
import '../services/notification/request_permission.dart';
import '../theme/loom_tokens.dart';
import '../widgets/loom/loom_card.dart';
import '../widgets/loom/loom_section_header.dart';
import '../widgets/loom/loom_status_chip.dart';

/// Detail view of a single weave.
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
    required this.weaveId,
    required this.onBack,
  });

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
    final bloc = context.read<WeaveBookBloc>();
    // Ask for the notification permission before the first active weave;
    // a refusal never blocks the start itself.
    await requestNotificationPermissionIfNeeded(context, widget.weaveId,
        service: bloc.notificationService, book: bloc.state.book);
    if (!mounted) return;
    bloc.add(WeaveStarted(widget.weaveId, _startDate));
    // The detail stays in place; hiding the form reveals the weave's new
    // status (Active) read from the bloc.
    setState(() => _showStartForm = false);
    warnAboutOverlappingReminders(context, widget.weaveId);
  }

  /// The start form for a draft weave: a start date (default today) and the
  /// confirm action.
  Widget _startForm() {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    return LoomCard(
      margin: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Start date',
            style: textTheme.labelLarge?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: Loom.space8),
          OutlinedButton(
            key: const ValueKey('start-date-field'),
            onPressed: _pickStartDate,
            child: Text(dateKey(_startDate)),
          ),
          const SizedBox(height: Loom.space12),
          FilledButton(
            onPressed: _startWeave,
            child: const Text('Start Weave'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final weave = context.watch<WeaveBookBloc>().state.book.weaveById(
          widget.weaveId,
        );
    if (weave == null) return const SizedBox.shrink();
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    return ListView(
      padding: const EdgeInsets.all(Loom.space16),
      children: [
        Row(
          children: [
            IconButton(
              tooltip: 'Back',
              icon: const Icon(Icons.arrow_back),
              onPressed: widget.onBack,
            ),
            const SizedBox(width: 4),
            Text(
              'Weave Detail',
              style: textTheme.labelLarge?.copyWith(
                color: scheme.onSurfaceVariant,
                letterSpacing: 0.3,
              ),
            ),
          ],
        ),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            LoomStatusAvatar(status: weave.status, size: Loom.avatarSizeLarge),
            const SizedBox(width: Loom.space12),
            Expanded(child: Text(weave.title, style: textTheme.headlineSmall)),
          ],
        ),
        const SizedBox(height: Loom.space12),
        Wrap(
          spacing: Loom.space8,
          runSpacing: Loom.space4,
          children: [
            LoomStatusChip(status: weave.status),
            if (weave.isStarted)
              Text(
                'Started ${Loom.shortDate(weave.startDate!)}',
                style: textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
          ],
        ),
        if (weave.description != null && weave.description!.isNotEmpty) ...[
          const SizedBox(height: Loom.space10),
          Text(
            weave.description!,
            style: textTheme.bodyLarge?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
        ],
        if (weave.status == WeaveStatus.draft) ...[
          const SizedBox(height: Loom.space16),
          if (_showStartForm)
            _startForm()
          else
            FilledButton(
              onPressed: () => setState(() => _showStartForm = true),
              child: const Text('Start'),
            ),
        ],
        LoomSectionHeader(
          label: weave.threads.length == 1 ? 'Thread' : 'Threads',
          count: weave.threads.length,
          padding: const EdgeInsets.fromLTRB(0, Loom.space20, 0, Loom.space8),
        ),
        for (final thread in weave.threads)
          LoomCard(
            margin: const EdgeInsets.symmetric(vertical: 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  thread.title,
                  style: textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: Loom.space6),
                Text(
                  thread.instruction,
                  style: textTheme.bodyMedium?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                if (thread.notifications.isEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: Loom.space8),
                    child: Text(
                      'No reminders',
                      style: textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  )
                else
                  for (final notification in thread.notifications)
                    Padding(
                      padding: const EdgeInsets.only(top: Loom.space8),
                      child: Row(
                        children: [
                          Icon(
                            Icons.notifications_outlined,
                            size: 16,
                            color: scheme.onSurfaceVariant,
                          ),
                          const SizedBox(width: Loom.space6),
                          Expanded(
                            child: Text(
                              notification.message.isNotEmpty
                                  ? '${notification.timeString} — '
                                        '${notification.message}'
                                  : notification.timeString,
                              style: textTheme.bodySmall?.copyWith(
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
              ],
            ),
          ),
      ],
    );
  }
}
