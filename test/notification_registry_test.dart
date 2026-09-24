import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:lesson_loom/services/notification/notification_registry.dart';

void main() {
  const key = 'weave-1|t1|n1|2026-08-24|08:00';

  group('NotificationRegistry', () {
    test('persists registrations across instances', () async {
      SharedPreferences.setMockInitialValues(const {});
      final prefs = await SharedPreferences.getInstance();

      final first = NotificationRegistry(prefs);
      first.put(key, 5);

      final second = NotificationRegistry(prefs);
      expect(second.idFor(key), 5);
      expect(second.nextId(), 6);
    });

    test('nextId is one above the largest in-use id', () async {
      SharedPreferences.setMockInitialValues({
        'lesson_loom.notifications': '{"a": 7, "b": 3}',
      });
      final registry = NotificationRegistry(
        await SharedPreferences.getInstance(),
      );
      expect(registry.nextId(), 8);
      registry.put('c', 8);
      expect(registry.nextId(), 9);
    });

    test('keysForWeave only returns the weave own keys', () async {
      SharedPreferences.setMockInitialValues(const {});
      final registry = NotificationRegistry(
        await SharedPreferences.getInstance(),
      );
      registry.put('weave-1|t1|n1|2026-08-24|08:00', 1);
      registry.put('weave-1|t2|n2|2026-08-24|09:00', 2);
      registry.put('weave-10|t1|n1|2026-08-24|08:00', 3);

      expect(registry.keysForWeave('weave-1'), hasLength(2));
      expect(registry.keysForWeave('weave-10'), hasLength(1));
    });

    test('clearWeave only drops the weave own entries', () async {
      SharedPreferences.setMockInitialValues(const {});
      final registry = NotificationRegistry(
        await SharedPreferences.getInstance(),
      );
      registry.put('weave-1|t1|n1|2026-08-24|08:00', 1);
      registry.put('weave-2|t1|n1|2026-08-24|08:00', 2);

      registry.clearWeave('weave-1');
      expect(registry.keysForWeave('weave-1'), isEmpty);
      expect(registry.keysForWeave('weave-2'), hasLength(1));
    });

    test('remove persists; unknown keys are ignored', () async {
      SharedPreferences.setMockInitialValues({
        'lesson_loom.notifications': '{"a": 1}',
      });
      final first = NotificationRegistry(await SharedPreferences.getInstance());
      first.remove('a');
      first.remove('does-not-exist');

      final second = NotificationRegistry(
        await SharedPreferences.getInstance(),
      );
      expect(second.idFor('a'), isNull);
    });

    test('corrupt storage degrades to an empty registry', () async {
      SharedPreferences.setMockInitialValues({
        'lesson_loom.notifications': 'not json at all',
      });
      final registry = NotificationRegistry(
        await SharedPreferences.getInstance(),
      );
      expect(registry.allKeys(), isEmpty);
      expect(registry.nextId(), 1);
    });

    test('non-integer values are ignored when decoding', () async {
      SharedPreferences.setMockInitialValues({
        'lesson_loom.notifications': '{"a": "oops", "b": 4}',
      });
      final registry = NotificationRegistry(
        await SharedPreferences.getInstance(),
      );
      expect(registry.idFor('a'), isNull);
      expect(registry.idFor('b'), 4);
    });
  });
}
