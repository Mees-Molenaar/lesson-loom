import 'package:flutter/material.dart';

import '../../models/weave.dart';
import '../weave_store.dart';

/// Prompts for the system notification permission at a weave activation
/// point (starting a weave).
///
/// The prompt only happens when this activation creates the first active
/// weave and the permission is still missing, matching the README's
/// contextual request. A refusal never blocks the activation: the caller
/// starts the weave either way, and a short note points at the system
/// settings.
Future<void> requestNotificationPermissionIfNeeded(
  WeaveStore store,
  BuildContext context,
) async {
  final service = store.notificationService;
  if (service == null) return;
  final alreadyActive = store.listWeaves().any(
    (weave) => weave.status == WeaveStatus.active,
  );
  if (alreadyActive) return;
  if (await service.hasPermission()) return;
  final granted = await service.requestPermission();
  if (!granted && context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
          'Notifications are off. Enable them in the system settings to get '
          'practice reminders.',
        ),
      ),
    );
  }
}
