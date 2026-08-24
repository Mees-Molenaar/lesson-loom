import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lesson_loom/main.dart' as app;

Future<void> launchApp(WidgetTester tester) async {
  app.main();
  await tester.pumpAndSettle();
}

Future<void> restartApp(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pumpAndSettle();
  await launchApp(tester);
}

Future<void> openPrimaryDestination(WidgetTester tester, String label) async {
  await tester.tap(find.text(label).last);
  await tester.pumpAndSettle();
}

Future<void> importWeaveDraft(
  WidgetTester tester,
  Map<String, Object?> configuration, {
  Iterable<String> reviewLabels = const [],
}) async {
  final prominentImport = find.widgetWithText(OutlinedButton, 'Import a Weave');
  if (prominentImport.evaluate().isNotEmpty) {
    await tester.tap(prominentImport);
  } else {
    await tester.tap(find.byTooltip('Add Weave'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ListTile, 'Import a Weave'));
  }
  await tester.pumpAndSettle();

  expect(find.text('Import a Weave'), findsWidgets);
  await tester.enterText(
    find.byKey(const ValueKey('import-json-field')),
    jsonEncode(configuration),
  );
  await tester.tap(find.byKey(const ValueKey('review-import-button')));
  await tester.pumpAndSettle();

  for (final label in reviewLabels) {
    expect(find.text(label), findsOneWidget);
  }
  await tester.tap(find.byKey(const ValueKey('confirm-import-button')));
  await tester.pumpAndSettle();
}
