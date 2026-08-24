import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  group('Today home page', () {
    testWidgets('is the initial page and provides primary navigation', (
      tester,
    ) async {
      // TODO: Launch the application and verify that Today is selected ahead
      // of the Weaves and History destinations.
    }, skip: true);

    testWidgets(
      'introduces Lesson Loom and offers Create and Import when no Weaves exist',
      (tester) async {
        // TODO: Start with empty storage and verify the introductory text and
        // the prominent Create a Weave and Import a Weave actions.
      },
      skip: true,
    );

    testWidgets(
      'always offers Create and Import through the app-bar Add Weave action',
      (tester) async {
        // TODO: Tap the Add Weave action and verify that its sheet contains
        // Create a Weave and Import a Weave.
      },
      skip: true,
    );

    testWidgets(
      'focuses on scheduled practices instead of prominent creation actions',
      (tester) async {
        // TODO: Seed Threads scheduled for today and verify that they are
        // grouped by Weave, while creation remains available only through the
        // compact app-bar action.
      },
      skip: true,
    );

    testWidgets('offers View Weaves when Weaves exist but none are active', (
      tester,
    ) async {
      // TODO: Seed a Draft Weave, verify the no-active-Weaves message, and
      // verify that View Weaves opens the Weaves page.
    }, skip: true);

    testWidgets('shows a neutral empty state when nothing is scheduled today', (
      tester,
    ) async {
      // TODO: Seed an Active Weave with no occurrence today and verify that
      // the page says nothing is scheduled without showing a failure state.
    }, skip: true);
  });
}
