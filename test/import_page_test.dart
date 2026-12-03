import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:lesson_loom/pages/import_page.dart';
import 'package:lesson_loom/prompts/import_prompt.dart';
import 'package:lesson_loom/services/weave_repository.dart';
import 'package:lesson_loom/services/weave_store.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  /// Records the arguments of every `Clipboard.setData` platform call.
  ///
  /// The test binding has no clipboard of its own, so the platform channel
  /// is mocked and the copy button's effect is observed through the calls
  /// it makes.
  final clipboardDataCalls = <Map<String, dynamic>>[];

  setUp(() {
    clipboardDataCalls.clear();
    TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
          if (call.method == 'Clipboard.setData') {
            clipboardDataCalls.add(call.arguments as Map<String, dynamic>);
          }
          return null;
        });
  });

  Future<void> pumpImportPage(WidgetTester tester) async {
    final prefs = await SharedPreferences.getInstance();
    await tester.pumpWidget(
      MaterialApp(
        home: ImportPage(
          store: await WeaveStore.createFromRepository(
            PrefsWeaveRepository(prefs),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('App bar shows an info button', (tester) async {
    await pumpImportPage(tester);
    expect(find.byKey(const ValueKey('import-info-button')), findsOneWidget);
    expect(find.byIcon(Icons.info_outline), findsOneWidget);
  });

  testWidgets('Info button opens the LLM instructions dialog', (tester) async {
    await pumpImportPage(tester);

    await tester.tap(find.byKey(const ValueKey('import-info-button')));
    await tester.pumpAndSettle();

    expect(find.text('Generate this with an LLM'), findsOneWidget);
    final selectable = tester.widget<SelectableText>(
      find.byType(SelectableText),
    );
    expect(selectable.data, importInstructions);
    expect(
      find.byKey(const ValueKey('copy-import-prompt-button')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('close-import-instructions')),
      findsOneWidget,
    );
  });

  testWidgets('Copy button copies the prompt, closes, and confirms', (
    tester,
  ) async {
    await pumpImportPage(tester);
    await tester.tap(find.byKey(const ValueKey('import-info-button')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('copy-import-prompt-button')));
    await tester.pumpAndSettle();

    expect(clipboardDataCalls.single['text'], importInstructions);
    expect(find.text('Generate this with an LLM'), findsNothing);
    expect(find.text('Copied to clipboard'), findsOneWidget);
  });

  testWidgets('Close button dismisses the dialog without copying', (
    tester,
  ) async {
    await pumpImportPage(tester);
    await tester.tap(find.byKey(const ValueKey('import-info-button')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('close-import-instructions')));
    await tester.pumpAndSettle();

    expect(find.text('Generate this with an LLM'), findsNothing);
    expect(clipboardDataCalls, isEmpty);
  });
}
