import 'package:flutter/material.dart';

import '../models/weave.dart';
import '../services/weave_store.dart';
import '../theme/loom_status.dart';
import '../theme/loom_tokens.dart';
import '../widgets/loom/loom_card.dart';
import '../widgets/loom/loom_empty_state.dart';
import '../widgets/loom/loom_status_chip.dart';
import '../widgets/loom/loom_time_chip.dart';
import 'create_weave_page.dart';
import 'history_question_page.dart';
import 'import_page.dart';

/// The primary destination: what is scheduled to practice today.
///
/// Shows one of four states:
/// * no weaves at all — a welcome message with prominent create/import
///   buttons;
/// * weaves exist but none is active — a 'View Weaves' shortcut;
/// * at least one active weave occurs today — one card per such weave, with
///   each thread's full instruction, reminder times, and its questions;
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
    // Create, import, and response writes mutate the shared store without
    // notifying listeners, so refresh Today after either route returns.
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
    return LoomEmptyState(
      icon: Icons.grid_on,
      title: 'Welcome to Lesson Loom',
      message:
          'Turn lessons into deliberate practice through timely reminders '
          'and thoughtful reflection.',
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

  Widget _noActiveState() {
    return LoomEmptyState(
      icon: Icons.view_stream,
      title: 'No active Weaves',
      children: [
        TextButton(
          onPressed: () => widget.onNavigate(1),
          child: const Text('View Weaves'),
        ),
      ],
    );
  }

  Widget _nothingScheduledState() {
    return LoomEmptyState(
      icon: Icons.check_circle_outline,
      title: 'Nothing is scheduled today',
      message: 'There are no practices on your schedule for today.',
    );
  }

  Widget _scheduledState(List<(Weave, List<Thread>)> scheduledToday) {
    final now = dateOnly(DateTime.now());
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, Loom.space8, 16, Loom.space24),
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: Loom.space16),
          child: Text(
            MaterialLocalizations.of(context).formatFullDate(now),
            style: textTheme.bodySmall?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
        ),
        for (final (weave, threads) in scheduledToday)
          _practiceCard(weave, threads),
      ],
    );
  }

  /// One card for a weave that has practices scheduled today.
  ///
  /// The card leads with the weave's status avatar and title, then shows each
  /// occurring thread with its full instruction, reminder times, and its
  /// questions with a neutral answered state and a way to write a response.
  Widget _practiceCard(Weave weave, List<Thread> threads) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final today = dateOnly(DateTime.now());
    final threadCount = weave.threads.length;
    return LoomCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Weave header: status avatar, title, and lifecycle summary.
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              LoomStatusAvatar(status: weave.status),
              const SizedBox(width: Loom.space12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      weave.title,
                      style: textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: Loom.space2),
                    Text(
                      '${weaveStatusLabel(weave.status)} · '
                      '${threadCount == 1 ? '1 Thread' : '$threadCount Threads'}',
                      style: textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          for (final thread in threads) ...[
            const SizedBox(height: Loom.space16),
            Text(
              thread.title,
              style: textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            if (thread.instruction.isNotEmpty) ...[
              const SizedBox(height: Loom.space8),
              Text(thread.instruction, style: textTheme.bodyLarge),
            ],
            if (thread.notifications.isNotEmpty) ...[
              const SizedBox(height: Loom.space16),
              Wrap(
                spacing: Loom.space8,
                runSpacing: Loom.space8,
                children: [
                  for (final notification in thread.notifications)
                    LoomTimeChip(time: notification.timeString),
                ],
              ),
            ],
            for (final notification in thread.notifications)
              for (final question in notification.questions)
                _questionBlock(today, weave, thread, question),
          ],
        ],
      ),
    );
  }

  /// One question on today's schedule, separated from the thread above by a
  /// quiet rule. Shows its neutral answered state, its full text, and a way
  /// to write or revisit a response.
  Widget _questionBlock(
    DateTime today,
    Weave weave,
    Thread thread,
    Question question,
  ) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final hasResponse = widget.store.getResponse(today, question.id) != null;
    return Container(
      margin: const EdgeInsets.only(top: Loom.space16),
      padding: const EdgeInsets.only(top: Loom.space16),
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: scheme.outlineVariant, width: 1)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          LoomToneChip(
            tone: hasResponse ? answeredTone(scheme) : unansweredTone(scheme),
            icon: hasResponse ? answeredIcon : unansweredIcon,
            label: hasResponse ? 'Answered' : 'Unanswered',
          ),
          const SizedBox(height: Loom.space12),
          Text(question.text, style: textTheme.bodyLarge),
          const SizedBox(height: Loom.space12),
          TextButton(
            onPressed: () => _openWriteResponse(weave, thread, question),
            child: const Text('Write a response'),
          ),
        ],
      ),
    );
  }

  /// Opens the reflection editor for one of today's questions.
  void _openWriteResponse(Weave weave, Thread thread, Question question) {
    final today = dateOnly(DateTime.now());
    // A live row for today carries the authored content the editor shows.
    final row = ThreadOccurrence(
      date: dateKey(today),
      weaveId: weave.id,
      weaveTitle: weave.title,
      threadId: thread.id,
      threadTitle: thread.title,
      instruction: thread.instruction,
      questions: const [],
    );
    final questionOccurrence = QuestionOccurrence(
      id: question.id,
      text: question.text,
      time: '',
    );
    _push(
      HistoryQuestionPage(
        store: widget.store,
        row: row,
        question: questionOccurrence,
      ),
    );
  }
}
