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

  @override
  String progressCount(int done, int total) {
    return '$done z $total';
  }

  @override
  String progressPercent(int percent) {
    return '$percent%';
  }

  @override
  String moreEntries(int count) {
    return '+$count więcej';
  }

  @override
  String nextUp(String text) {
    return 'Następne: $text';
  }

  @override
  String nextUpWithDuration(String text, int minutes) {
    return 'Następne: $text, ~$minutes min';
  }

  @override
  String countdownToday(String title) {
    return '$title dziś';
  }

  @override
  String countdownTomorrow(String title) {
    return '$title jutro';
  }

  @override
  String countdownInDays(String title, int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days dni',
      one: '1 dzień',
    );
    return '$title za $_temp0';
  }
}
