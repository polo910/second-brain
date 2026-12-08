import 'dart:ui' show Color;

import 'package:material_ui/material_ui.dart' show HSLColor;

/// Changes HSL lightness by [delta] (−1..1), clamped.
Color shiftLightness(Color c, double delta) {
  final hsl = HSLColor.fromColor(c);
  return hsl.withLightness((hsl.lightness + delta).clamp(0.0, 1.0)).toColor();
}

/// Shadow color of a tile: its tint with lightness lowered by 35% (spec 5.1).
Color tintShadow(Color tint) => shiftLightness(tint, -0.35);

/// Top color of the tile gradient: tint ~4% lighter (spec 5.1).
Color tintTop(Color tint) => shiftLightness(tint, 0.04);
