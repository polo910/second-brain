import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'theme/app_theme.dart';

void main() {
  runApp(const ProviderScope(child: SecondBrainApp()));
}

class SecondBrainApp extends ConsumerWidget {
  const SecondBrainApp({super.key, this.home = const Scaffold()});

  final Widget home;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themes = themesFor(ref.watch(themeChoiceProvider));
    return MaterialApp(
      theme: themes.theme,
      darkTheme: themes.darkTheme,
      themeMode: themes.mode,
      themeAnimationDuration: themeTransitionDuration,
      themeAnimationCurve: Curves.easeInOut,
      home: home,
    );
  }
}
