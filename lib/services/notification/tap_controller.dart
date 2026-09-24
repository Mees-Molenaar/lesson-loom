import 'dart:async';

import 'notification_service.dart';

/// Delivers notification taps to the UI.
///
/// Taps are posted both for hot starts (the app is running when the user
/// taps a notification) and cold starts (a tap that launched the app). A
/// cold-start tap arrives before any UI exists, so it is held as pending
/// until the UI calls [takePending].
class NotificationTapController {
  final StreamController<NotificationTap> _controller =
      StreamController.broadcast();
  NotificationTap? _pending;

  /// The tap received before the UI was ready, if any. Consumes it.
  NotificationTap? takePending() {
    final tap = _pending;
    _pending = null;
    return tap;
  }

  /// Taps received while the UI is listening.
  Stream<NotificationTap> get onTapped => _controller.stream;

  /// Delivers [tap]: immediately to listeners, or as pending when no UI is
  /// listening yet (cold start).
  void post(NotificationTap tap) {
    if (_controller.hasListener) {
      _controller.add(tap);
    } else {
      _pending = tap;
    }
  }

  Future<void> dispose() => _controller.close();
}
