import 'package:material_ui/material_ui.dart';

/// Figma "GloUp app for development" — section 04 · Home & discovery
/// (nodes 3-2, 4-2, 5-2, 6-2, 67-2).
///
/// Values are read from Figma's inspector on the 03 Home frame (390 wide).
abstract final class HomeDesignTokens {
  static const pageBackground = Color(0xFFF3F4F6);
  static const surface = Color(0xFFFFFFFF);
  static const textPrimary = Color(0xFF262A30);
  static const textSecondary = Color(0xFF5D636C);

  /// Placeholders, struck-through MRP, muted icons.
  static const textHint = Color(0xFF9AA0A8);
  static const border = Color(0xFFE4E7EB);

  /// Selected chips, "Next slot" text, Copy button, "See all".
  static const accentBlue = Color(0xFF2E6FA6);
  static const accentBlueBg = Color(0xFFE8F3FC);
  static const accentBlueBorder = Color(0xFFA9D2F3);

  /// Offer text on Favorites ("50% off").
  static const offerGreen = Color(0xFF3B956B);

  /// Dark rating pill and offer-badge background.
  static const ratingPillBg = Color(0xFF262A30);
  static const ratingPillText = Color(0xFFFFFFFF);
  static const offerBadgeBg = Color(0xFF262A30);
  static const offerBadgeText = Color(0xFFFFFFFF);

  /// Male / Female segmented control track.
  static const segmentTrack = Color(0xFFE9EBEE);

  /// Inactive carousel dot.
  static const dotInactive = Color(0xFFC9CED5);

  static const heroBannerBg = Color(0xFF262A30);
  static const modalScrim = Color(0x99000000);

  /// Card shadows (salon cards use the stronger contact shadow).
  static const List<BoxShadow> cardShadow = [
    BoxShadow(
      color: Color(0x0D14181E),
      blurRadius: 18,
      offset: Offset(0, 6),
    ),
    BoxShadow(
      color: Color(0x0F14181E),
      blurRadius: 2,
      offset: Offset(0, 1),
    ),
  ];
  static const List<BoxShadow> salonCardShadow = [
    BoxShadow(
      color: Color(0x0D14181E),
      blurRadius: 18,
      offset: Offset(0, 6),
    ),
    BoxShadow(
      color: Color(0x1414181E),
      blurRadius: 2,
      offset: Offset(0, 1),
    ),
  ];

  /// Selected segment tab shadow.
  static const List<BoxShadow> segmentShadow = [
    BoxShadow(color: Color(0x14000000), blurRadius: 3, offset: Offset(0, 1)),
  ];

  static const double cardRadius = 18;
  static const double tileRadius = 22;
  static const double bannerRadius = 22;
  static const double chipRadius = 10;
  static const double headerBottomRadius = 24;
  static const double sheetTopRadius = 24;
  static const double screenGutter = 16;

  /// Figma frame width the layouts are designed on.
  static const double designWidth = 390;
}
