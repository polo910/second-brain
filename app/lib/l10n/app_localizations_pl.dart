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

  @override
  String tileDone(int count) {
    return 'Ukończone ($count)';
  }

  @override
  String get tileEmpty => 'Na razie nic tu nie ma.';

  @override
  String get tileRename => 'Zmień nazwę';

  @override
  String get tileTint => 'Odcień';

  @override
  String get tileSize => 'Rozmiar';

  @override
  String get tileSizeSmall => 'Mały';

  @override
  String get tileSizeMedium => 'Średni';

  @override
  String get tileSizeLarge => 'Duży';

  @override
  String get tileMoveUp => 'Przesuń wyżej';

  @override
  String get tileMoveDown => 'Przesuń niżej';

  @override
  String get tileHide => 'Schowaj kafelek';

  @override
  String get entryRename => 'Zmień nazwę';

  @override
  String get entryMove => 'Przenieś do innego kafelka';

  @override
  String get entryDelete => 'Usuń';

  @override
  String entryDeleted(String label) {
    return 'Usunięto: $label';
  }

  @override
  String tileHidden(String title) {
    return 'Schowano: $title';
  }

  @override
  String get undo => 'Cofnij';

  @override
  String get save => 'Zapisz';

  @override
  String get cancel => 'Anuluj';

  @override
  String get nameLabel => 'Nazwa';

  @override
  String get tintBlush => 'róż';

  @override
  String get tintLavender => 'lawenda';

  @override
  String get tintSky => 'błękit';

  @override
  String get tintSand => 'piasek';

  @override
  String get tintMint => 'mięta';

  @override
  String get tintCloud => 'chmurka';

  @override
  String get settingsTitle => 'Ustawienia';

  @override
  String get settingsTheme => 'Motyw';

  @override
  String get themeSystem => 'Według systemu';

  @override
  String get themePowder => 'Pudrowy';

  @override
  String get themeCool => 'Chłodny';

  @override
  String get themeWarm => 'Ciepły';

  @override
  String get themeCute => 'Cute';

  @override
  String get themeDark => 'Ciemny';

  @override
  String get settingsReduceMotion => 'Ogranicz ruch';

  @override
  String get settingsReduceMotionHint =>
      'Bez fizyki kafelków, tylko łagodne przejścia';

  @override
  String get tileAttention => 'Do sprawdzenia';

  @override
  String get loginTitle => 'Zaloguj się';

  @override
  String get loginSubtitle =>
      'Twój drugi mózg czeka. Wybierz, jak chcesz wejść.';

  @override
  String get loginEmailLabel => 'E-mail';

  @override
  String get loginSendCode => 'Wyślij kod';

  @override
  String loginCodeSent(String email) {
    return 'Wysłaliśmy kod na $email.';
  }

  @override
  String get loginCodeLabel => 'Kod z maila';

  @override
  String get loginVerify => 'Zaloguj';

  @override
  String get loginChangeEmail => 'Zmień e-mail';

  @override
  String get loginGoogle => 'Kontynuuj z Google';

  @override
  String get loginApple => 'Kontynuuj z Apple';

  @override
  String get loginOr => 'albo';

  @override
  String get loginInvalidEmail => 'To nie wygląda na adres e-mail.';

  @override
  String get loginError => 'Nie udało się zalogować. Spróbuj jeszcze raz.';

  @override
  String get loginAdultNote => 'Aplikacja jest dla osób dorosłych.';

  @override
  String get settingsSignOut => 'Wyloguj się';
}
