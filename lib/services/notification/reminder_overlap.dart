import 'package:flutter/material.dart';

import '../../models/weave.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../blocs/weave_book_bloc.dart';
import '../../domain/weave_book.dart';

/// The times of day (minutes) at which [weave] has a reminder.
Set<int> reminderTimes(Weave weave) {
  return {
    for (final thread in weave.threads)
      for (final notification in thread.notifications)
        notification.timeOfDayMinutes,
  };
}

/// The titles of other active weaves that have at least one reminder at a
/// time of day shared with [weave].
///
/// The scheduler notifies for every active notification entry, so starting a
/// weave whose times overlap another active weave means the user will get a
/// notification from each. Because reminder times were not visible in the UI,
/// such duplicates were impossible to see coming.
List<String> overlappingReminderTitles(WeaveBook book, Weave weave) {
  final times = reminderTimes(weave);
  if (times.isEmpty) return const [];
  return [
    for (final other in book.weaves)
      if (other.id != weave.id && other.status == WeaveStatus.active)
        if (reminderTimes(other).any(times.contains)) other.title,
  ];
}

/// Shows a note below the current screen when [startedWeaveId] is now active
/// and overlaps the reminder times of another active weave. Does nothing
/// when there is no overlap.
void warnAboutOverlappingReminders(
  BuildContext context,
  String startedWeaveId,
) {
  final book = _bookOf(context);
  if (book == null) return;
  final weave = book.weaveById(startedWeaveId);
  if (weave == null || weave.status != WeaveStatus.active) return;
  final titles = overlappingReminderTitles(book, weave);
  if (titles.isEmpty || !context.mounted) return;
  final quoted = titles.map((title) => '"$title"').join(' and ');
  final scheme = Theme.of(context).colorScheme;
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Row(
        children: [
          Icon(
            Icons.notifications_active,
            size: 18,
            color: scheme.onInverseSurface,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Heads up: reminders will also come from $quoted at the same '
              'time. You will get a notification from each.',
            ),
          ),
        ],
      ),
    ),
  );
}

/// Reads the current book from the context, if a bloc is available.
WeaveBook? _bookOf(BuildContext context) {
  final bloc = context.read<WeaveBookBloc>();
  return bloc.state.book;
}
