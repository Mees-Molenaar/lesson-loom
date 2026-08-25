import 'package:flutter/material.dart';

import 'pages/archived_weaves_page.dart';
import 'pages/create_weave_page.dart';
import 'pages/history_page.dart';
import 'pages/import_page.dart';
import 'pages/today_page.dart';
import 'pages/weaves_page.dart';
import 'services/weave_store.dart';
import 'widgets/add_weave_menu.dart';
import 'widgets/history_filter_dialog.dart';

export 'pages/history_page.dart';
export 'pages/weaves_page.dart';

/// Root shell of Lesson Loom.
///
/// Provides the three primary destinations (Today, Weaves, History) through a
/// Material [NavigationBar]. Pages switch destinations by calling the
/// [onNavigate] callback they receive with the destination index
/// (0 Today, 1 Weaves, 2 History). The shared app bar offers the 'Add Weave'
/// action on every destination.
class AppShell extends StatefulWidget {
  const AppShell({super.key, required this.store});

  final WeaveStore store;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  static const List<String> _titles = ['Today', 'Weaves', 'History'];

  int _selectedIndex = 0;
  int _selectionGeneration = 0;

  /// The applied History filter; null means no filter.
  HistoryFilter? _historyFilter;

  void _onNavigate(int index) {
    setState(() {
      _selectedIndex = index;
      // Destinations stay alive offstage inside the IndexedStack and would
      // otherwise keep a stale build, so every selection hands each
      // destination a fresh key and its page is rebuilt from the store.
      _selectionGeneration++;
    });
  }

  void _push(Widget page) {
    Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => page))
        .then((_) {
          // The pushed page may have changed the store, so rebuild the
          // destinations once control returns to this shell.
          if (mounted) setState(() {});
        });
  }

  /// Opens the History filter dialog with one option per weave that has at
  /// least one past occurrence row, including archived weaves.
  Future<void> _openHistoryFilter() async {
    final rows = widget.store.pastOccurrences();
    // Rows arrive newest day first, so a weave's first appearance marks its
    // most recent day.
    final seenWeaveIds = <String>{};
    final weaveIdsByDay = <String, List<String>>{};
    for (final row in rows) {
      if (!seenWeaveIds.add(row.weaveId)) continue;
      weaveIdsByDay.putIfAbsent(row.date, () => <String>[]).add(row.weaveId);
    }
    final days = weaveIdsByDay.keys.toList()..sort((a, b) => b.compareTo(a));
    final options = <WeaveFilterOption>[];
    for (final day in days) {
      // Within a day the store lists weaves oldest first; present the most
      // recently created weave first, matching the rest of the app. Each
      // weave offers all of its threads, even ones without past rows, so a
      // filter can target a thread that matches no history.
      for (final weaveId in weaveIdsByDay[day]!.reversed) {
        final weave = widget.store.weaveById(weaveId);
        if (weave == null) continue;
        options.add(WeaveFilterOption(weave: weave, threads: weave.threads));
      }
    }
    final filter = await showHistoryFilterDialog(
      context,
      weaves: options,
      current: _historyFilter,
    );
    if (!mounted) return;
    setState(() {
      // A filter with no selected fields means the user cleared everything,
      // which the shell stores as no filter.
      _historyFilter = filter != null && !filter.isEmpty ? filter : null;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_titles[_selectedIndex]),
        actions: [
          // The archive view is only relevant on the Weaves destination.
          if (_selectedIndex == 1)
            IconButton(
              tooltip: 'Archived Weaves',
              icon: const Icon(Icons.archive_outlined),
              onPressed: () => _push(ArchivedWeavesPage(store: widget.store)),
            ),
          // The filter applies only to the History destination.
          if (_selectedIndex == 2)
            IconButton(
              tooltip: 'Filter history',
              icon: const Icon(Icons.filter_list),
              onPressed: _openHistoryFilter,
            ),
          AddWeaveMenu(
            onCreate: () => _push(CreateWeavePage(store: widget.store)),
            onImport: () => _push(ImportPage(store: widget.store)),
          ),
        ],
      ),
      body: IndexedStack(
        index: _selectedIndex,
        children: [
          TodayPage(
            key: ValueKey('today-$_selectionGeneration'),
            store: widget.store,
            onNavigate: _onNavigate,
          ),
          WeavesPage(
            key: ValueKey('weaves-$_selectionGeneration'),
            store: widget.store,
          ),
          HistoryPage(
            key: ValueKey('history-$_selectionGeneration'),
            store: widget.store,
            onNavigate: _onNavigate,
            filter: _historyFilter,
            onClearFilters: () => setState(() => _historyFilter = null),
          ),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedIndex,
        onDestinationSelected: _onNavigate,
        destinations: const [
          NavigationDestination(icon: Icon(Icons.today), label: 'Today'),
          NavigationDestination(icon: Icon(Icons.view_stream), label: 'Weaves'),
          NavigationDestination(icon: Icon(Icons.history), label: 'History'),
        ],
      ),
    );
  }
}
