import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app_shell.dart';
import 'blocs/weave_book_bloc.dart';
import 'services/notification/notification_registry.dart';
import 'services/notification/notification_scheduler.dart';
import 'services/notification/notification_service.dart';
import 'services/notification/tap_controller.dart';
import 'services/weave_repository.dart';
import 'theme/loom_theme.dart';
import 'widgets/loom/loom_splash.dart';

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
  WeaveBookBloc? _bloc;
  NotificationTapController? _tapController;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _initialize();
  }

  Future<void> _initialize() async {
    final tapController = NotificationTapController();
    WeaveBookBloc bloc;
    // Notifications are an enhancement, never a launch blocker: if the
    // plugin fails to initialize the app still runs without reminders.
    try {
      final service = LocalNotificationService();
      await service.initialize(onTapped: tapController.post);
      final prefs = await SharedPreferences.getInstance();
      final scheduler = NotificationScheduler(
        service: service,
        registry: NotificationRegistry(prefs),
      );
      bloc = WeaveBookBloc(
        repository: await PrefsWeaveRepository.create(),
        notificationScheduler: scheduler,
      );
    } catch (error) {
      bloc = WeaveBookBloc(
        repository: await PrefsWeaveRepository.create(),
      );
      await tapController.dispose();
      _tapController = null;
      // Keep the debug button useful while diagnosing plugin issues.
      debugPrint('Lesson Loom: notifications disabled: $error');
    }
    bloc.add(const LoadWeaves());
    if (!mounted) return;
    setState(() {
      _bloc = bloc;
      _tapController = tapController;
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);
    if (state != AppLifecycleState.resumed) return;
    // Re-anchor alarms in the device timezone and extend the rolling
    // window whenever the app comes back to the foreground.
    _bloc?.add(const LoadWeaves());
  }

  @override
  void dispose() {
    _tapController?.dispose();
    _bloc?.close();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bloc = _bloc;
    return MaterialApp(
      title: 'Lesson Loom',
      debugShowCheckedModeBanner: false,
      theme: LoomTheme.light(),
      darkTheme: LoomTheme.dark(),
      themeMode: ThemeMode.system,
      home: bloc == null
          ? const LoomSplash()
          : MultiBlocProvider(
              providers: [
                BlocProvider.value(value: bloc),
              ],
              child: AppShell(tapController: _tapController),
            ),
    );
  }
}
