import 'package:flutter/material.dart';

/// Design tokens for Lesson Loom.
///
/// Central source of truth for corner radii, spacing, and component sizes,
/// mirroring the exact target values in `docs/design-system/tokens.json`.
/// Every screen composes these values so the app shares one visual rhythm.
abstract final class Loom {
  /// Corner radii, from tight (chips, fields) to loose (cards, dialogs).
  static const double radiusSmall = 10;
  static const double radiusMedium = 14;
  static const double radiusLarge = 20;
  static const double radiusDialog = 28;
  static const double radiusPill = 999;

  /// The spacing scale. Use one of these instead of ad-hoc values.
  static const double space2 = 2;
  static const double space4 = 4;
  static const double space6 = 6;
  static const double space8 = 8;
  static const double space10 = 10;
  static const double space12 = 12;
  static const double space16 = 16;
  static const double space20 = 20;
  static const double space24 = 24;
  static const double space32 = 32;
  static const double space48 = 48;
  static const double space64 = 64;

  /// Component metrics.
  static const double cardPadding = 16;
  static const double cardGap = 6;
  static const double sectionTopGap = 20;

  /// Icon sizes: [iconSize] is a standard control icon, [metadataIconSize] a
  /// small supporting glyph (clocks, dots).
  static const double iconSize = 24;
  static const double metadataIconSize = 16;

  /// Status avatars: [avatarSize] on standard cards, [avatarListSize] in
  /// dense lists (where several cards must stay reachable at once), and
  /// [avatarSizeLarge] on detail pages.
  static const double avatarSize = 44;
  static const double avatarListSize = 36;
  static const double avatarSizeLarge = 56;

  /// Empty state: a [emptyStatePlate]-sized soft plate holding a
  /// [emptyStateIcon]-sized outline symbol.
  static const double emptyStatePlate = 72;
  static const double emptyStateIcon = 34;

  /// Interactive targets must stay at least this square (logical pixels).
  static const double minimumTapTarget = 48;

  /// Navigation bar minimum height before device safe-area needs.
  static const double navigationBarMinHeight = 68;

  /// Dialog content is capped at [dialogMaxWidth].
  static const double dialogMaxWidth = 560;

  /// Responsive reading/collection column widths (600px and above).
  static const double readingMaxWidth = 640;
  static const double collectionMaxWidth = 840;

  /// Formats [date] as a short neutral date (e.g. 'Jan 15, 2025').
  static String shortDate(DateTime date) {
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    return '${months[date.month - 1]} ${date.day}, ${date.year}';
  }
}

/// A calm semantic color tone for one state (status, answered, ...).
///
/// [container] is the chip or avatar background, [onContainer] the label and
/// icon color on top of it, and [color] the small accent (for example the
/// chip's dot). Per the design system the accent reuses [onContainer].
class LoomTone {
  const LoomTone({
    required this.color,
    required this.container,
    required this.onContainer,
  });

  final Color color;
  final Color container;
  final Color onContainer;
}
