import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:lesson_loom/app_shell.dart';
import 'package:lesson_loom/main.dart';
import 'package:lesson_loom/pages/today_page.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('App shell shows the three primary destinations', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const LessonLoomApp());
    await tester.pumpAndSettle();

    final navigationBar = tester.widget<NavigationBar>(
      find.byType(NavigationBar),
    );
    expect(navigationBar.selectedIndex, 0);
    expect(
      navigationBar.destinations.cast<NavigationDestination>().map(
        (destination) => destination.label,
      ),
      orderedEquals(['Today', 'Weaves', 'History']),
    );
    expect(find.byType(TodayPage), findsOneWidget);
  });

  testWidgets('Tapping a navigation destination switches pages', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const LessonLoomApp());
    await tester.pumpAndSettle();

    // The last match is the NavigationBar label (the page's app bar title
    // matches too while the page is built inside the IndexedStack).
    await tester.tap(find.text('Weaves').last);
    await tester.pumpAndSettle();

    expect(
      tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex,
      1,
    );
    expect(find.byType(WeavesPage), findsOneWidget);

    await tester.tap(find.text('History').last);
    await tester.pumpAndSettle();

    expect(
      tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex,
      2,
    );
    expect(find.byType(HistoryPage), findsOneWidget);
  });
}
