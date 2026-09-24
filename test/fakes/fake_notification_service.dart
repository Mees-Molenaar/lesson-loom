import 'package:lesson_loom/services/notification/notification_service.dart';

/// In-memory [NotificationService] for tests.
///
/// Records every scheduled and cancelled notification and lets tests
/// simulate the permission state.
class FakeNotificationService implements NotificationService {
  /// Pending notifications, keyed by platform id. Cancelling an id removes
  /// it, matching the plugin's semantics.
  final Map<int, ScheduledFakeNotification> scheduled = {};
  final List<int> cancelledIds = [];

  int requestPermissionCalls = 0;
  bool _permission = true;

  /// Simulates the system permission state.
  bool get hasPermissionValue => _permission;
  set permission(bool value) => _permission = value;

  int get pendingCount => scheduled.length;

  @override
  Future<void> initialize({
    required void Function(NotificationTap) onTapped,
  }) async {}

  @override
  Future<bool> hasPermission() async => _permission;

  @override
  Future<bool> requestPermission() async {
    requestPermissionCalls++;
    return _permission;
  }

  @override
  Future<void> schedule(
    int id, {
    required DateTime when,
    required String title,
    required String body,
    required String payload,
  }) async {
    scheduled[id] = ScheduledFakeNotification(
      when: when,
      title: title,
      body: body,
      payload: payload,
    );
  }

  @override
  Future<void> cancel(int id) async {
    scheduled.remove(id);
    cancelledIds.add(id);
  }
}

class ScheduledFakeNotification {
  const ScheduledFakeNotification({
    required this.when,
    required this.title,
    required this.body,
    required this.payload,
  });

  final DateTime when;
  final String title;
  final String body;
  final String payload;
}
