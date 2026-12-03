import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'blocs/weave_book_bloc.dart';
import 'domain/weave_book.dart';
import 'pages/archived_weaves_page.dart';
import 'pages/create_weave_page.dart';
import 'pages/history_page.dart';
import 'pages/import_page.dart';
import 'pages/today_page.dart';
import 'pages/weaves_page.dart';
import 'services/notification/debug_notification_service.dart';
import 'services/notification/notification_service.dart';
import 'services/notification/tap_controller.dart';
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
class AppShell extends StatelessWidget {
  const AppShell({super.key, this.tapController});

  /// Delivers notification taps for navigation. `null` when notifications
  /// are disabled for this run.
  final NotificationTapController? tapController;

  @override
  Widget build(BuildContext context) {
    final state = context.watch<WeaveBookBloc>().state;
    return _AppShell(state: state, tapController: tapController);
  }
}

/// The stateful body of [AppShell]. It reads the current [WeaveBookBlocState]
/// from the context and hands the navigation target to the pages.
class _AppShell extends StatefulWidget {
  const _AppShell({required this.state, this.tapController});

  final WeaveBookBlocState state;
  final NotificationTapController? tapController;

  @override
  State<_AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<_AppShell> {
  static const List<String> _titles = ['Today', 'Weaves', 'History'];

  int _selectedIndex = 0;
  int _selectionGeneration = 0;

  /// The applied History filter; null means no filter.
  HistoryFilter? _historyFilter;

  /// Weave to open in the Weaves destination after a notification tap.
  /// Consumed by the next WeavesPage build; manual navigation clears it.
  String? _tappedWeaveId;

  StreamSubscription<NotificationTap>? _tapSubscription;

  @override
  void initState() {
    super.initState();
    final tapController = widget.tapController;
    if (tapController == null) return;
    _tapSubscription = tapController.onTapped.listen(_handleTap);
    // A tap that landed while this shell was still starting (app launched
    // from a notification) is handed over here instead of streamed.
    _handleTap(tapController.takePending());
  }

  @override
  void dispose() {
    _tapSubscription?.cancel();
    super.dispose();
  }

  void _onNavigate(int index) {
    setState(() {
      _selectedIndex = index;
      // Destinations stay alive offstage inside the IndexedStack and would
      // otherwise keep a stale build, so every selection hands each
      // destination a fresh key and its page is rebuilt from the store.
      _selectionGeneration++;
      // Manual navigation opens the plain list, not the tapped weave.
      _tappedWeaveId = null;
    });
  }

  /// Opens the tapped weave in the Weaves destination, once.
  void _handleTap(NotificationTap? tap) {
    if (tap == null) return;
    setState(() {
      _tappedWeaveId = tap.weaveId;
      _selectedIndex = 1;
      _selectionGeneration++;
    });
    // The WeavesPage rebuilt on the next frame consumes the id; clear it
    // only after that frame so later rebuilds (returned pushed pages, new
    // selections) open the plain list instead of re-opening the weave.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(() => _tappedWeaveId = null);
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

  /// Debug-build tooling: schedules a test notification 30 s out so real
  /// Android delivery can be verified by hand.
  Future<void> _sendDebugNotification() async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      final fireAt = await DebugNotificationService.instance
          .scheduleTestNotification();
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            'Test notification scheduled for $fireAt. Check the shade.',
          ),
        ),
      );
    } on PlatformException catch (error) {
      messenger.showSnackBar(
        SnackBar(content: Text('Debug notification failed: ${error.message}')),
      );
    } catch (error) {
      messenger.showSnackBar(
        SnackBar(content: Text('Debug notification failed: $error')),
      );
    }
  }

  /// Opens the History filter dialog with one option per weave that has at
  /// least one past occurrence row, including archived weaves.
  Future<void> _openHistoryFilter() async {
    final rows = pastOccurrences(widget.state.book);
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
        final weave = widget.state.book.weaveById(weaveId);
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
          // Debug-only trigger to verify real notification delivery.
          if (kDebugMode)
            IconButton(
              tooltip: 'Schedule a test notification in 30 s',
              icon: const Icon(Icons.notifications_active_outlined),
              onPressed: _sendDebugNotification,
            ),
          // The archive view is only relevant on the Weaves destination.
          if (_selectedIndex == 1)
            IconButton(
              tooltip: 'Archived Weaves',
              icon: const Icon(Icons.archive_outlined),
              onPressed: () => _push(const ArchivedWeavesPage()),
            ),
          // The filter applies only to the History destination.
          if (_selectedIndex == 2)
            IconButton(
              tooltip: 'Filter history',
              icon: const Icon(Icons.filter_list),
              onPressed: _openHistoryFilter,
            ),
          AddWeaveMenu(
            onCreate: () => _push(const CreateWeavePage()),
            onImport: () => _push(const ImportPage()),
          ),
        ],
      ),
      body: IndexedStack(
        index: _selectedIndex,
        children: [
          TodayPage(
            key: ValueKey('today-$_selectionGeneration'),
            onNavigate: _onNavigate,
          ),
          WeavesPage(
            key: ValueKey('weaves-$_selectionGeneration'),
            initialWeaveId: _tappedWeaveId,
          ),
          HistoryPage(
            key: ValueKey('history-$_selectionGeneration'),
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
