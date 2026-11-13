import 'dart:async';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app_shell.dart';
import 'theme/loom_theme.dart';
import 'widgets/loom/loom_splash.dart';
import 'services/notification/notification_registry.dart';
import 'services/notification/notification_scheduler.dart';
import 'services/notification/notification_service.dart';
import 'services/notification/tap_controller.dart';
import 'services/weave_store.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const LessonLoomApp());
}

class LessonLoomApp extends StatefulWidget {
  const LessonLoomApp({super.key});

  @override
  State<LessonLoomApp> createState() => _LessonLoomAppState();
}

class _LessonLoomAppState extends State<LessonLoomApp>
    with WidgetsBindingObserver {
  WeaveStore? _store;
  NotificationTapController? _tapController;
  bool _resyncScheduled = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // Notifications are an enhancement, never a launch blocker: if the
    // plugin fails to initialize the app still runs without reminders.
    _initialize();
  }

  Future<void> _initialize() async {
    final tapController = NotificationTapController();
    WeaveStore store;
    NotificationTapController? controllerForUi = tapController;
    try {
      final service = LocalNotificationService();
      await service.initialize(onTapped: tapController.post);
      final prefs = await SharedPreferences.getInstance();
      final scheduler = NotificationScheduler(
        service: service,
        registry: NotificationRegistry(prefs),
      );
      store = await WeaveStore.create(notificationScheduler: scheduler);
      // Self-heal: resync all alarms (extends the rolling window, replaces
      // lost alarms, cancels stale ones).
      unawaited(scheduler.resyncAll(store.listWeaves()));
    } catch (error) {
      // Notifications disabled for this run; the rest of the app works.
      store = await WeaveStore.create();
      await tapController.dispose();
      controllerForUi = null;
      // Keep the debug button useful while diagnosing plugin issues.
      debugPrint('Lesson Loom: notifications disabled: $error');
    }
    if (!mounted) return;
    setState(() {
      _store = store;
      _tapController = controllerForUi;
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);
    if (state != AppLifecycleState.resumed) return;
    // Re-anchor alarms in the device timezone and extend the rolling
    // window whenever the app comes back to the foreground.
    if (_resyncScheduled) return;
    final store = _store;
    final scheduler = store?.notificationScheduler;
    if (store == null || scheduler == null) return;
    _resyncScheduled = true;
    unawaited(
      scheduler
          .resyncAll(store.listWeaves())
          .whenComplete(() => _resyncScheduled = false),
    );
  }

  @override
  void dispose() {
    _tapController?.dispose();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final store = _store;
    return MaterialApp(
      title: 'Lesson Loom',
      debugShowCheckedModeBanner: false,
      theme: LoomTheme.light(),
      darkTheme: LoomTheme.dark(),
      themeMode: ThemeMode.system,
      home: store == null
          ? const LoomSplash()
          : AppShell(store: store, tapController: _tapController),
    );
  }
}
