import 'package:flutter/material.dart';

import 'app_shell.dart';
import 'services/weave_store.dart';

void main() {
  // The integration test helper restarts the app by calling main() again in
  // the same process, so main() must stay synchronous and free of top-level
  // state.
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const LessonLoomApp());
}

/// Root widget: a [MaterialApp] themed for Lesson Loom that loads the shared
/// [WeaveStore] and uses the navigation shell as its home.
class LessonLoomApp extends StatefulWidget {
  const LessonLoomApp({super.key});

  @override
  State<LessonLoomApp> createState() => _LessonLoomAppState();
}

class _LessonLoomAppState extends State<LessonLoomApp> {
  WeaveStore? _store;

  @override
  void initState() {
    super.initState();
    WeaveStore.create().then((store) {
      if (mounted) setState(() => _store = store);
    });
  }

  @override
  Widget build(BuildContext context) {
    final store = _store;
    return MaterialApp(
      title: 'Lesson Loom',
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.teal),
      ),
      home: store == null
          ? const Scaffold(body: Center(child: Text('Loading Lesson Loom')))
          : AppShell(store: store),
    );
  }
}
