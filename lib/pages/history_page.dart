import 'package:flutter/material.dart';

import '../models/weave.dart';
import '../services/weave_store.dart';
import '../theme/loom_status.dart';
import '../theme/loom_tokens.dart';
import '../widgets/history_filter_dialog.dart';
import '../widgets/loom/loom_card.dart';
import '../widgets/loom/loom_empty_state.dart';
import '../widgets/loom/loom_section_header.dart';
import '../widgets/loom/loom_status_chip.dart';
import 'history_question_page.dart';

/// The History destination: past question occurrences and their reflections.
class HistoryPage extends StatefulWidget {
  const HistoryPage({
    super.key,
    required this.store,
    required this.onNavigate,
    required this.filter,
    required this.onClearFilters,
  });

  /// The shared weave store.
  final WeaveStore store;

  /// Selects a primary destination by index (0 Today, 1 Weaves, 2 History).
  final ValueChanged<int> onNavigate;

  /// The applied filter; null shows every past occurrence.
  final HistoryFilter? filter;

  /// Clears the applied filter in the owning shell.
  final VoidCallback onClearFilters;

  @override
  State<HistoryPage> createState() => _HistoryPageState();
}

class _HistoryPageState extends State<HistoryPage> {
  @override
  Widget build(BuildContext context) {
    final filter = widget.filter;
    final rows = widget.store.pastOccurrences();
    final visibleRows = filter == null
        ? rows
        : rows
              .where(
                (row) =>
                    row.weaveId == filter.weaveId &&
                    (filter.threadId == null ||
                        row.threadId == filter.threadId),
              )
              .toList();
    if (filter == null && visibleRows.isEmpty) {
      return _emptyState();
    }
    // The store returns rows strictly before today, newest day first, then
    // weave and authored thread order within a day. Group by day, keeping
    // day order; the weave order within a day is chosen by _dateSection.
    final groups = <String, List<ThreadOccurrence>>{};
    for (final row in visibleRows) {
      groups.putIfAbsent(row.date, () => []).add(row);
    }
    // History is bounded by the stored occurrences, so the sections are
    // laid out eagerly inside a scroll view instead of a lazy ListView.
    final content = visibleRows.isEmpty
        ? Expanded(
            child: LoomEmptyState(
              icon: Icons.filter_list_off,
              title: 'No history matches these filters',
            ),
          )
        : Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(Loom.space16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (var index = 0; index < groups.entries.length; index++)
                    _dateSection(
                      groups.entries.elementAt(index).key,
                      groups.entries.elementAt(index).value,
                      isFirst: index == 0,
                    ),
                ],
              ),
            ),
          );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [if (filter != null) _filterBar(filter), content],
    );
  }

  /// The bar above the list while a filter is active: a chip per active
  /// level (weave, then thread) and the 'Clear filters' action.
  Widget _filterBar(HistoryFilter filter) {
    final weave = filter.weaveId == null
        ? null
        : widget.store.weaveById(filter.weaveId!);
    Thread? thread;
    if (filter.threadId != null && weave != null) {
      for (final value in weave.threads) {
        if (value.id == filter.threadId) {
          thread = value;
          break;
        }
      }
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          if (weave != null) InputChip(label: Text(weave.title)),
          if (thread != null) InputChip(label: Text(thread.title)),
          TextButton(
            key: const ValueKey('clear-history-filters'),
            onPressed: widget.onClearFilters,
            child: const Text('Clear filters'),
          ),
        ],
      ),
    );
  }

  /// One section for a single day: the formatted date header, each weave
  /// occurring that day, and one card per historical question.
  Widget _dateSection(
    String date,
    List<ThreadOccurrence> rows, {
    required bool isFirst,
  }) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final children = <Widget>[
      LoomSectionHeader(
        label: MaterialLocalizations.of(context)
            .formatFullDate(dateFromKey(date)),
        count: rows.length,
        padding: EdgeInsets.fromLTRB(
          0,
          isFirst ? 4 : Loom.sectionTopGap,
          0,
          Loom.space8,
        ),
      ),
    ];
    // The store orders weaves within a day by creation order; present
    // them newest first so the most recently added weave and its open
    // questions stay at the top of the list.
    final weavesById = <String, List<ThreadOccurrence>>{};
    for (final row in rows) {
      weavesById.putIfAbsent(row.weaveId, () => []).add(row);
    }
    for (final weaveId in weavesById.keys.toList().reversed) {
      final weaveRows = weavesById[weaveId]!;
      children.add(
        Padding(
          padding: const EdgeInsets.only(top: Loom.space8),
          child: Text(
            weaveRows.first.weaveTitle,
            style: textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
          ),
        ),
      );
      for (final row in weaveRows) {
        children.add(
          Padding(
            padding: const EdgeInsets.only(top: Loom.space8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  row.threadTitle,
                  style: textTheme.bodyLarge?.copyWith(
                    fontWeight: FontWeight.w500,
                  ),
                ),
                Text(
                  row.instruction,
                  style: textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        );
        for (final question in row.questions) {
          children.add(_questionCard(row, question));
        }
      }
    }
    return Column(
      key: ValueKey('history-date-$date'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: children,
    );
  }

  /// One tappable card for a single historical question and its status.
  ///
  /// The tap opens the question's occurrence detail page.
  Widget _questionCard(ThreadOccurrence row, QuestionOccurrence question) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final response = widget.store.getResponse(
      dateFromKey(row.date),
      question.id,
    );
    return LoomCard(
      onTap: () {
        Navigator.of(context)
            .push(
              MaterialPageRoute<void>(
                builder: (_) => HistoryQuestionPage(
                  store: widget.store,
                  row: row,
                  question: question,
                ),
              ),
            )
            .then((_) {
              // The detail page may have stored a response, so rebuild the
              // list once the occurrence detail is dismissed.
              if (mounted) setState(() {});
            });
      },
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            question.text,
            style: textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w500),
          ),
          const SizedBox(height: Loom.space8),
          LoomToneChip(
            tone: response == null
                ? unansweredTone(scheme)
                : answeredTone(scheme),
            icon: response == null ? unansweredIcon : answeredIcon,
            label: response == null ? 'Unanswered' : 'Answered',
          ),
          if (response != null) ...[
            const SizedBox(height: Loom.space8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(Loom.space12),
              decoration: BoxDecoration(
                color: scheme.surfaceContainerHigh,
                borderRadius: BorderRadius.circular(Loom.radiusMedium),
              ),
              child: Text(response, style: textTheme.bodyMedium),
            ),
          ],
        ],
      ),
    );
  }

  /// Shown when no past occurrences exist yet.
  Widget _emptyState() {
    return LoomEmptyState(
      icon: Icons.history,
      title: 'No history yet',
      message: 'Past questions and reflections will appear here.',
    );
  }
}
