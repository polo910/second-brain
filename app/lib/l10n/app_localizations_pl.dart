// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Polish (`pl`).
class AppLocalizationsPl extends AppLocalizations {
  AppLocalizationsPl([String locale = 'pl']) : super(locale);

  @override
  String get greetingMorning => 'Dzień dobry';

  @override
  String get greetingAfternoon => 'Cześć';

  @override
  String get greetingEvening => 'Dobry wieczór';

  @override
  String get greetingNight => 'Spokojnej nocy';

  @override
  String get quickAddHint => 'Wrzuć coś…';

  @override
  String get chatButton => 'Rozmowa';
}
