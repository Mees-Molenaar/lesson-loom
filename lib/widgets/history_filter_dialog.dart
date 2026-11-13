import 'package:flutter/material.dart';

import '../models/weave.dart';
import '../theme/loom_tokens.dart';
import 'loom/loom_dialog.dart';

/// An applied History filter.
///
/// [HistoryFilter(null, null)] represents "no filter".
class HistoryFilter {
  const HistoryFilter({this.weaveId, this.threadId});

  /// The id of the selected weave, or null when filtering is not active.
  final String? weaveId;

  /// The id of the selected thread within the selected weave.
  final String? threadId;

  /// Whether no filter is applied.
  bool get isEmpty => weaveId == null && threadId == null;

  @override
  bool operator ==(Object other) =>
      other is HistoryFilter &&
      other.weaveId == weaveId &&
      other.threadId == threadId;

  @override
  int get hashCode => Object.hash(weaveId, threadId);

  @override
  String toString() => 'HistoryFilter($weaveId, $threadId)';
}

/// One weave option in the History filter dialog.
class WeaveFilterOption {
  const WeaveFilterOption({required this.weave, required this.threads});

  /// The weave the option is shown for.
  final Weave weave;

  /// The threads selectable for this weave.
  final List<Thread> threads;
}

/// Shows the History filter dialog and returns the applied [HistoryFilter].
///
/// Returns null when the user cancels. Selection starts from [current] when
/// it is non-null. Weave selection is single-choice (re-tapping deselects),
/// and thread options only appear once a weave is selected; deselecting the
/// weave also clears the thread selection.
Future<HistoryFilter?> showHistoryFilterDialog(
  BuildContext context, {
  required List<WeaveFilterOption> weaves,
  HistoryFilter? current,
}) {
  return showDialog<HistoryFilter>(
    context: context,
    builder: (dialogContext) =>
        _HistoryFilterDialog(weaves: weaves, current: current),
  );
}

class _HistoryFilterDialog extends StatefulWidget {
  const _HistoryFilterDialog({required this.weaves, required this.current});

  final List<WeaveFilterOption> weaves;
  final HistoryFilter? current;

  @override
  State<_HistoryFilterDialog> createState() => _HistoryFilterDialogState();
}

class _HistoryFilterDialogState extends State<_HistoryFilterDialog> {
  String? _selectedWeaveId;
  String? _selectedThreadId;

  @override
  void initState() {
    super.initState();
    final current = widget.current;
    if (current != null && current.weaveId != null) {
      _selectedWeaveId = current.weaveId;
      _selectedThreadId = current.threadId;
    }
  }

  void _selectWeave(String? weaveId) {
    setState(() {
      if (_selectedWeaveId == weaveId) {
        // Re-tapping the selected weave deselects it and its thread.
        _selectedWeaveId = null;
        _selectedThreadId = null;
      } else {
        _selectedWeaveId = weaveId;
        _selectedThreadId = null;
      }
    });
  }

  void _selectThread(String threadId) {
    setState(() {
      _selectedThreadId = _selectedThreadId == threadId ? null : threadId;
    });
  }

  @override
  Widget build(BuildContext context) {
    return LoomDialog(
      icon: Icons.filter_list,
      title: 'Filter history',
      content: SizedBox(
        width: 360,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final option in widget.weaves) ...[
                CheckboxListTile(
                  key: ValueKey('history-weave-filter-${option.weave.id}'),
                  value: option.weave.id == _selectedWeaveId,
                  title: Text(option.weave.title),
                  onChanged: (_) => _selectWeave(option.weave.id),
                ),
                // Thread options nest directly under their weave so they
                // stay visible next to the selected weave while the list
                // scrolls.
                if (option.weave.id == _selectedWeaveId)
                  for (final thread in option.threads)
                    Padding(
                      padding: const EdgeInsets.only(
                        left: Loom.space24,
                        right: Loom.space24,
                      ),
                      child: CheckboxListTile(
                        key: ValueKey('history-thread-filter-${thread.id}'),
                        value: thread.id == _selectedThreadId,
                        title: Text(thread.title),
                        dense: true,
                        onChanged: (_) => _selectThread(thread.id),
                      ),
                    ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          key: const ValueKey('apply-history-filters'),
          onPressed: () => Navigator.of(context).pop(
            HistoryFilter(
              weaveId: _selectedWeaveId,
              threadId: _selectedWeaveId == null ? null : _selectedThreadId,
            ),
          ),
          child: const Text('Apply filters'),
        ),
      ],
    );
  }
}
