import 'package:flutter/material.dart';

import '../models/weave.dart';
import 'loom_tokens.dart';

/// The display name of a [WeaveStatus].
String weaveStatusLabel(WeaveStatus status) {
  switch (status) {
    case WeaveStatus.draft:
      return 'Draft';
    case WeaveStatus.active:
      return 'Active';
    case WeaveStatus.paused:
      return 'Paused';
    case WeaveStatus.finished:
      return 'Finished';
    case WeaveStatus.archived:
      return 'Archived';
  }
}

/// The icon shown for a saved (answered) reflection.
const answeredIcon = Icons.check_circle_outline;

/// The icon shown for a reflection with no saved response.
const unansweredIcon = Icons.chat_bubble_outline;

/// Semantic styling for the weave lifecycle states.
///
/// Each state has one icon and one calm botanical tone, resolved against the
/// ambient brightness so chips and avatars stay legible in light and dark
/// themes alike. Values mirror `docs/design-system/tokens.json`.
extension LoomStatus on WeaveStatus {
  /// The icon that represents this state.
  IconData get icon => switch (this) {
    WeaveStatus.draft => Icons.edit_outlined,
    WeaveStatus.active => Icons.play_circle_outline,
    WeaveStatus.paused => Icons.pause_circle_outline,
    WeaveStatus.finished => Icons.check_circle_outline,
    WeaveStatus.archived => Icons.archive_outlined,
  };

  /// The tone for this state in [scheme]'s brightness.
  LoomTone tone(ColorScheme scheme) {
    final light = scheme.brightness == Brightness.light;
    return switch (this) {
      WeaveStatus.draft => light ? _draftLight : _draftDark,
      WeaveStatus.active => light ? _activeLight : _activeDark,
      WeaveStatus.paused => light ? _pausedLight : _pausedDark,
      WeaveStatus.finished => light ? _finishedLight : _finishedDark,
      WeaveStatus.archived => light ? _archivedLight : _archivedDark,
    };
  }
}

// Lifecycle tones, light and dark. The accent `color` reuses `onContainer`.
const _draftLight = LoomTone(
  color: Color(0xFF536058),
  container: Color(0xFFEDEFE9),
  onContainer: Color(0xFF536058),
);
const _draftDark = LoomTone(
  color: Color(0xFFC1CCC3),
  container: Color(0xFF303D34),
  onContainer: Color(0xFFC1CCC3),
);
const _activeLight = LoomTone(
  color: Color(0xFF365B37),
  container: Color(0xFFE2EFDF),
  onContainer: Color(0xFF365B37),
);
const _activeDark = LoomTone(
  color: Color(0xFFB0D4A8),
  container: Color(0xFF2B4430),
  onContainer: Color(0xFFB0D4A8),
);
const _pausedLight = LoomTone(
  color: Color(0xFF76591F),
  container: Color(0xFFF6ECCE),
  onContainer: Color(0xFF76591F),
);
const _pausedDark = LoomTone(
  color: Color(0xFFE7CF95),
  container: Color(0xFF493D23),
  onContainer: Color(0xFFE7CF95),
);
const _finishedLight = LoomTone(
  color: Color(0xFF425C76),
  container: Color(0xFFE4EBF2),
  onContainer: Color(0xFF425C76),
);
const _finishedDark = LoomTone(
  color: Color(0xFFB7CCE1),
  container: Color(0xFF2D3D4C),
  onContainer: Color(0xFFB7CCE1),
);
const _archivedLight = LoomTone(
  color: Color(0xFF536058),
  container: Color(0xFFEDEFE9),
  onContainer: Color(0xFF536058),
);
const _archivedDark = LoomTone(
  color: Color(0xFFC1CCC3),
  container: Color(0xFF303D34),
  onContainer: Color(0xFFC1CCC3),
);

/// Answered/unanswered are reflection states, deliberately independent of the
/// lifecycle tones: answered is teal, unanswered a neutral stone that carries
/// no urgency.
const _answeredLight = LoomTone(
  color: Color(0xFF153F38),
  container: Color(0xFFD9EDE6),
  onContainer: Color(0xFF153F38),
);
const _answeredDark = LoomTone(
  color: Color(0xFFB5EBDD),
  container: Color(0xFF245046),
  onContainer: Color(0xFFB5EBDD),
);
const _unansweredLight = LoomTone(
  color: Color(0xFF536058),
  container: Color(0xFFEDEFE9),
  onContainer: Color(0xFF536058),
);
const _unansweredDark = LoomTone(
  color: Color(0xFFC1CCC3),
  container: Color(0xFF303D34),
  onContainer: Color(0xFFC1CCC3),
);

/// The tone used for an answered question in History.
LoomTone answeredTone(ColorScheme scheme) =>
    scheme.brightness == Brightness.light ? _answeredLight : _answeredDark;

/// The tone used for an unanswered question in History.
LoomTone unansweredTone(ColorScheme scheme) =>
    scheme.brightness == Brightness.light ? _unansweredLight : _unansweredDark;
