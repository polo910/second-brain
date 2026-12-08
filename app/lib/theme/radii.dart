/// Corner radius scale used across the app. Tiles use `tileRadius` in
/// `tiles/tile_card.dart` (22 small, 28 medium/large); everything else
/// takes a value from here instead of a bare number.
abstract final class AppRadii {
  /// Sheet grab handle (4 pt tall pill).
  static const double handle = 2;

  /// Small checkbox drop (22 pt square).
  static const double checkbox = 7;

  /// Ink ripple on list rows.
  static const double row = 12;

  /// Inner panels inside tiles (chips, list rows).
  static const double inset = 14;

  /// Photos in chat.
  static const double photo = 16;

  /// Chat bubbles.
  static const double bubble = 20;

  /// Text fields ("Wrzuć coś…", chat input, onboarding name).
  static const double field = 22;

  /// Top corners of the tile detail sheet.
  static const double sheet = 28;
}
