import 'package:material_ui/material_ui.dart' show IconData;

/// Phosphor Bold icon font, bundled in assets/fonts (MIT license).
/// Codepoints come from Phosphor 2.1; only icons we use are listed.
const _font = 'PhosphorBold';

/// Closed list of tile icons (spec 4.2). The AI may only use these names;
/// the list is pasted into the `create_tile` tool description.
/// Names are snake_case versions of Phosphor icon names.
const Map<String, IconData> tileIcons = {
  'sparkle': IconData(0xe6a2, fontFamily: _font),
  'check_square': IconData(0xe186, fontFamily: _font),
  'list_checks': IconData(0xeadc, fontFamily: _font),
  'heart': IconData(0xe2a8, fontFamily: _font),
  'barbell': IconData(0xe0b6, fontFamily: _font),
  'shopping_cart': IconData(0xe41e, fontFamily: _font),
  'basket': IconData(0xe964, fontFamily: _font),
  'snowflake': IconData(0xe5aa, fontFamily: _font),
  'lightbulb': IconData(0xe2dc, fontFamily: _font),
  'cake': IconData(0xe780, fontFamily: _font),
  'gift': IconData(0xe276, fontFamily: _font),
  'calendar': IconData(0xe108, fontFamily: _font),
  'clock': IconData(0xe19a, fontFamily: _font),
  'alarm': IconData(0xe006, fontFamily: _font),
  'bell': IconData(0xe0ce, fontFamily: _font),
  'book_open': IconData(0xe0e6, fontFamily: _font),
  'books': IconData(0xe758, fontFamily: _font),
  'graduation_cap': IconData(0xe62c, fontFamily: _font),
  'briefcase': IconData(0xe0ee, fontFamily: _font),
  'laptop': IconData(0xe586, fontFamily: _font),
  'house': IconData(0xe2c2, fontFamily: _font),
  'broom': IconData(0xec54, fontFamily: _font),
  'washing_machine': IconData(0xede8, fontFamily: _font),
  'plant': IconData(0xebae, fontFamily: _font),
  'leaf': IconData(0xe2da, fontFamily: _font),
  'flower': IconData(0xe75e, fontFamily: _font),
  'sun': IconData(0xe472, fontFamily: _font),
  'moon': IconData(0xe330, fontFamily: _font),
  'cloud': IconData(0xe1aa, fontFamily: _font),
  'drop': IconData(0xe210, fontFamily: _font),
  'coffee': IconData(0xe1c2, fontFamily: _font),
  'fork_knife': IconData(0xe262, fontFamily: _font),
  'cooking_pot': IconData(0xe764, fontFamily: _font),
  'carrot': IconData(0xed38, fontFamily: _font),
  'pill': IconData(0xe700, fontFamily: _font),
  'first_aid': IconData(0xe56e, fontFamily: _font),
  'tooth': IconData(0xe9cc, fontFamily: _font),
  'bathtub': IconData(0xe81e, fontFamily: _font),
  'shower': IconData(0xe776, fontFamily: _font),
  'bed': IconData(0xe0cc, fontFamily: _font),
  'person_simple_run': IconData(0xe730, fontFamily: _font),
  'bicycle': IconData(0xe0d6, fontFamily: _font),
  'heartbeat': IconData(0xe2ac, fontFamily: _font),
  'brain': IconData(0xe74e, fontFamily: _font),
  'smiley': IconData(0xe436, fontFamily: _font),
  'music_notes': IconData(0xe340, fontFamily: _font),
  'film_strip': IconData(0xe792, fontFamily: _font),
  'game_controller': IconData(0xe26e, fontFamily: _font),
  'paint_brush': IconData(0xe6f0, fontFamily: _font),
  'pencil': IconData(0xe3ae, fontFamily: _font),
  'notebook': IconData(0xe34e, fontFamily: _font),
  'airplane': IconData(0xe002, fontFamily: _font),
  'car': IconData(0xe112, fontFamily: _font),
  'map_pin': IconData(0xe316, fontFamily: _font),
  'wallet': IconData(0xe68a, fontFamily: _font),
  'piggy_bank': IconData(0xea04, fontFamily: _font),
  'credit_card': IconData(0xe1d2, fontFamily: _font),
  'receipt': IconData(0xe3ec, fontFamily: _font),
  'phone': IconData(0xe3b8, fontFamily: _font),
  'chats': IconData(0xe17c, fontFamily: _font),
  'users': IconData(0xe4d6, fontFamily: _font),
  'baby': IconData(0xe774, fontFamily: _font),
  'dog': IconData(0xe74a, fontFamily: _font),
  'cat': IconData(0xe748, fontFamily: _font),
  'paw_print': IconData(0xe648, fontFamily: _font),
  'star': IconData(0xe46a, fontFamily: _font),
  'target': IconData(0xe47c, fontFamily: _font),
  'trophy': IconData(0xe67e, fontFamily: _font),
  'flag': IconData(0xe244, fontFamily: _font),
  'scales': IconData(0xe750, fontFamily: _font),
};

/// Icons used by the app UI itself (not by tiles).
abstract final class AppIcons {
  static const gear = IconData(0xe270, fontFamily: _font);
  static const check = IconData(0xe182, fontFamily: _font);
  static const plus = IconData(0xe3d4, fontFamily: _font);
  static const chatsCircle = IconData(0xe17e, fontFamily: _font);
  static const paperPlane = IconData(0xe396, fontFamily: _font);
}

/// Aliases for names the AI is likely to use.
const Map<String, String> _aliases = {
  'dumbbell': 'barbell',
  'gym': 'barbell',
  'fridge': 'snowflake',
};

const fallbackIconName = 'sparkle';

/// Icon for [name]; unknown names fall back to `sparkle`.
IconData tileIcon(String name) =>
    tileIcons[_aliases[name] ?? name] ?? tileIcons[fallbackIconName]!;
