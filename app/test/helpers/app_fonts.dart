import 'package:flutter/services.dart';

/// Loads Nunito and Phosphor so golden images show real glyphs
/// instead of the test font's boxes.
Future<void> loadAppFonts() async {
  final nunito = FontLoader('Nunito');
  for (final w in ['Regular', 'Medium', 'SemiBold', 'Bold']) {
    nunito.addFont(rootBundle.load('assets/fonts/Nunito-$w.ttf'));
  }
  await nunito.load();

  final phosphor = FontLoader('PhosphorBold')
    ..addFont(rootBundle.load('assets/fonts/Phosphor-Bold.ttf'));
  await phosphor.load();
}
