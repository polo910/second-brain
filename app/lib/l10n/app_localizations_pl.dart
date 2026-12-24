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
  String quotaProgress(int count, int goal) {
    return '$count z $goal w tym tygodniu';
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
  String pantryRunningOut(String name) {
    return '$name, pewnie się kończy';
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
  String get entryDue => 'Zmień termin';

  @override
  String get entryNoDue => 'Bez terminu';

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
  String get settingsHaptics => 'Wibracje';

  @override
  String get settingsExactAlarms => 'Dokładne godziny przypomnień';

  @override
  String get settingsExactAlarmsHint =>
      'Tylko dla przypomnień o godzinie, którą podasz wprost. Zwykle przychodzą z kilkuminutowym opóźnieniem.';

  @override
  String get physicsTuningTitle => 'Strojenie fizyki';

  @override
  String get physicsTuningHint =>
      'Przytrzymaj i przesuń kafelek, by sprawdzić ustawienia';

  @override
  String get physicsPreview => 'Podgląd';

  @override
  String get physicsStiffness => 'Sztywność ścianek';

  @override
  String get physicsDamping => 'Tłumienie';

  @override
  String get physicsNeighbor => 'Sztywność sąsiadów';

  @override
  String get physicsMaxDeform => 'Maksymalna deformacja';

  @override
  String get physicsPressReach => 'Promień wgniecenia';

  @override
  String get physicsPressDepth => 'Głębokość wgniecenia';

  @override
  String get physicsInertia => 'Siła bezwładności';

  @override
  String get physicsReset => 'Przywróć domyślne';

  @override
  String get physicsCopy => 'Skopiuj wartości';

  @override
  String get physicsCopied => 'Skopiowano do schowka';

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

  @override
  String get consentTitle => 'Zanim porozmawiamy';

  @override
  String get consentIntro =>
      'Rozmowę i szybkie wrzucanie obsługuje zewnętrzny model sztucznej inteligencji. Żeby to działało, musimy mu wysyłać część Twoich danych.';

  @override
  String get consentWhatTitle => 'Co wysyłamy';

  @override
  String get consentWhat =>
      'Twoje wiadomości, wpisy z pola „Wrzuć coś…”, zdjęcia, które dodasz, oraz krótki opis Twoich kafelków, rutyn i zapamiętanych faktów.';

  @override
  String get consentWhoTitle => 'Do kogo';

  @override
  String consentWho(String provider) {
    return 'Do dostawcy modelu: $provider. Dane nie służą do trenowania modelu.';
  }

  @override
  String get consentWhyTitle => 'Po co';

  @override
  String get consentWhy =>
      'Żeby zrozumieć, co mówisz, zapisać to we właściwym miejscu i napisać krótkie teksty na kafelkach.';

  @override
  String get consentHealth =>
      'Jeśli sam(a) wpiszesz coś o zdrowiu (np. „weź leki”), to też trafi do modelu. Nie pytamy o diagnozy ani leki.';

  @override
  String get consentWithdraw =>
      'Zgodę możesz w każdej chwili wycofać w Ustawieniach. Bez niej rozmowa nie działa, ale pulpit tak.';

  @override
  String get consentCheckbox =>
      'Zgadzam się na wysyłanie tych danych, także treści o zdrowiu, jeśli je podam.';

  @override
  String get consentAccept => 'Dalej';

  @override
  String get consentLater => 'Nie teraz';

  @override
  String get settingsAiConsent => 'Zgoda na AI';

  @override
  String get settingsAiConsentOn => 'Rozmowa z AI jest włączona';

  @override
  String get settingsAiConsentOff => 'Bez zgody rozmowa z AI nie działa';

  @override
  String get chatTitle => 'Asystent AI';

  @override
  String get chatHint => 'Napisz, co masz w głowie…';

  @override
  String get chatSend => 'Wyślij';

  @override
  String get chatEmpty =>
      'Powiedz, co chcesz zapamiętać, a ja to zapiszę i przypomnę.';

  @override
  String get chatSaving => 'Zapisuję…';

  @override
  String get chatOffline =>
      'Brak połączenia — wrzuć to przez pulpit, posortuję później';

  @override
  String get confirmArchiveQuestionStart => 'Schować';

  @override
  String get confirmDeleteQuestionStart => 'Usunąć';

  @override
  String get chatDemoReply =>
      'Tryb demo: tu odpowie asystent AI. Połącz apkę z Supabase, żeby rozmawiać naprawdę.';

  @override
  String get chatSaveToInbox => 'Zapisz do Skrzynki';

  @override
  String get chatSavedToInbox =>
      'Zapisane w Skrzynce — posortuję, gdy wróci internet';

  @override
  String get chatSavedToInboxLater => 'Zapisane w Skrzynce — posortuję później';

  @override
  String get chatRateLimited => 'Za dużo wiadomości naraz. Spróbuj za chwilę.';

  @override
  String get chatUnavailable => 'Asystent jest chwilowo niedostępny.';

  @override
  String get chatConsentNeeded =>
      'Bez zgody na AI czat nie działa. Możesz ją dać w Ustawieniach.';

  @override
  String get chatSignedOut => 'Sesja wygasła. Zaloguj się ponownie.';

  @override
  String get chatInvalid => 'Tej wiadomości nie udało się wysłać.';

  @override
  String get chatRetry => 'Spróbuj ponownie';

  @override
  String get chatYou => 'Ty';

  @override
  String get confirmArchive => 'Schowaj';

  @override
  String get confirmDelete => 'Usuń';

  @override
  String get confirmYes => 'Tak';

  @override
  String get confirmKeep => 'Zostaw';

  @override
  String get tileAskAi => 'Powiedz AI';

  @override
  String quickAddedTo(String tiles) {
    return 'Dodano do: $tiles';
  }

  @override
  String get quickSaved => 'Zapisano';

  @override
  String get quickSavedLater => 'Zapisano — posortuję później';

  @override
  String get quickDemo => 'W trybie demo wpisy się nie zapisują';

  @override
  String get onboardingGreeting =>
      'Cześć! Zadam kilka krótkich pytań, żeby ułożyć Twój pulpit. O czym najczęściej zapominasz?';

  @override
  String get welcomeTitle => 'Cześć! Jak masz na imię?';

  @override
  String get welcomeBody =>
      'Pomogę Ci pamiętać o rzeczach, żebyś nie musiał(a) trzymać wszystkiego w głowie.';

  @override
  String get welcomeNameHint => 'Imię';

  @override
  String get welcomeNext => 'Dalej';

  @override
  String get welcomeSkip => 'Pomiń na razie';

  @override
  String get chatReport => 'Zgłoś';

  @override
  String get chatReportTitle => 'Co jest nie tak z odpowiedzią?';

  @override
  String get chatReportOffTarget => 'Nietrafiona';

  @override
  String get chatReportInappropriate => 'Niewłaściwa';

  @override
  String get chatReported => 'Dziękuję, zgłoszone';

  @override
  String notifPermissionWhy(String title) {
    return 'Żeby przypomnieć Ci „$title”, potrzebuję zgody na powiadomienia.';
  }

  @override
  String get notifPermissionContinue => 'Dalej';

  @override
  String notifMorning(String what) {
    return 'Dziś rano: $what';
  }

  @override
  String notifAfternoon(String what) {
    return 'Dziś po południu: $what';
  }

  @override
  String notifEvening(String what) {
    return 'Dziś wieczór: $what';
  }

  @override
  String notifGroupMorning(int count) {
    return '$count rzeczy na rano';
  }

  @override
  String notifGroupAfternoon(int count) {
    return '$count rzeczy na popołudnie';
  }

  @override
  String notifGroupEvening(int count) {
    return '$count rzeczy na wieczór';
  }

  @override
  String notifGroupAt(int count, String time) {
    return '$count rzeczy o $time';
  }

  @override
  String get notifHidden => 'Masz przypomnienie';

  @override
  String get notifChannel => 'Przypomnienia';

  @override
  String get notifActionDone => 'Zrobione';

  @override
  String get notifActionLater => 'Za godzinę';

  @override
  String get notifActionTomorrow => 'Jutro';

  @override
  String get settingsPrivacy => 'Prywatność i dane';

  @override
  String get settingsHideContent => 'Ukryj treść powiadomień';

  @override
  String get settingsHideContentHint =>
      'Na ekranie blokady tylko „Masz przypomnienie”';

  @override
  String get settingsExport => 'Pobierz moje dane';

  @override
  String get settingsExportReady =>
      'Plik z Twoimi danymi jest gotowy. Link działa 15 minut.';

  @override
  String get settingsExportOpen => 'Otwórz';

  @override
  String get settingsCopyLink => 'Kopiuj link';

  @override
  String get settingsDeletePhotos => 'Usuń zdjęcia lodówki';

  @override
  String get settingsDeletePhotosHint =>
      'Same znikają po 30 dniach. Produkty w spiżarni zostają.';

  @override
  String get settingsDeletePhotosDone => 'Zdjęcia usunięte';

  @override
  String get settingsClearChat => 'Usuń historię chatu';

  @override
  String get settingsClearChatDone => 'Historia chatu usunięta';

  @override
  String get settingsPrivacyPolicy => 'Polityka prywatności';

  @override
  String get settingsDeleteAccount => 'Usuń konto';

  @override
  String get settingsDeleteTitle => 'Usunąć konto i wszystkie dane?';

  @override
  String get settingsDeleteBody =>
      'Usuniemy kafelki, rzeczy, rutyny, rozmowy i zapamiętane fakty. Tego nie da się cofnąć.';

  @override
  String get settingsDeleteConfirm => 'Usuń na zawsze';

  @override
  String get settingsActionFailed =>
      'Nie udało się. Sprawdź połączenie i spróbuj ponownie.';

  @override
  String get chartEmpty => 'Pierwszy pomiar pojawi się tu po zapisaniu.';

  @override
  String chartPoint(String value, String date) {
    return '$value · $date';
  }

  @override
  String get chartDeletePoint => 'Usuń pomiar';

  @override
  String get chartPointDeleted => 'Usunięto pomiar';

  @override
  String chartValue(String label, String value) {
    return '$label: $value';
  }

  @override
  String chartChangeUp(String label, String value, String diff, int weeks) {
    String _temp0 = intl.Intl.pluralLogic(
      weeks,
      locale: localeName,
      other: '$weeks tygodni',
      few: '$weeks tygodnie',
      one: 'tydzień',
    );
    return '$label: $value, o $diff więcej niż $_temp0 temu';
  }

  @override
  String chartChangeDown(String label, String value, String diff, int weeks) {
    String _temp0 = intl.Intl.pluralLogic(
      weeks,
      locale: localeName,
      other: '$weeks tygodni',
      few: '$weeks tygodnie',
      one: 'tydzień',
    );
    return '$label: $value, o $diff mniej niż $_temp0 temu';
  }

  @override
  String chartChangeSame(String label, String value, String diff, int weeks) {
    String _temp0 = intl.Intl.pluralLogic(
      weeks,
      locale: localeName,
      other: '$weeks tygodni',
      few: '$weeks tygodnie',
      one: 'tydzień',
    );
    return '$label: $value, tyle samo co $_temp0 temu';
  }

  @override
  String chartForecast(String value) {
    return 'przy tym tempie $value za 4 tygodnie';
  }

  @override
  String weekBarsDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count dni',
      one: '1 dzień',
    );
    return '$_temp0 w tygodniu';
  }

  @override
  String statStreak(int count) {
    return '$count dni z rzędu';
  }

  @override
  String statOfLast7(int count) {
    return '$count z ostatnich 7 dni';
  }

  @override
  String get chatPhoto => 'Dodaj zdjęcie';

  @override
  String get chatPhotoCamera => 'Zrób zdjęcie';

  @override
  String get chatPhotoGallery => 'Wybierz z galerii';

  @override
  String get chatPhotoFailed =>
      'Nie udało się wysłać zdjęcia. Spróbuj jeszcze raz.';

  @override
  String get chatPhotoLabel => 'Zdjęcie';

  @override
  String get memoryTitle => 'Co o mnie pamiętasz';

  @override
  String get memoryIntro =>
      'To fakty, które asystent AI zapamiętał z rozmów. Dostaje je przy każdej wiadomości. Usuń te, których nie chcesz.';

  @override
  String get memoryEmpty => 'Na razie nic tu nie ma.';

  @override
  String get memoryLoadFailed => 'Nie udało się wczytać. Sprawdź połączenie.';

  @override
  String get memoryRetry => 'Spróbuj ponownie';

  @override
  String get memoryDelete => 'Usuń';

  @override
  String get memoryDeleteTitle => 'Usunąć ten fakt?';

  @override
  String get memoryDeleted => 'Usunięte';

  @override
  String get lockSetting => 'Blokada biometrią';

  @override
  String get lockSettingHint =>
      'Odcisk palca, twarz albo kod telefonu przy otwieraniu apki';

  @override
  String get lockReason => 'Odblokuj Second Brain';

  @override
  String get lockTitle => 'Apka jest zablokowana';

  @override
  String get lockUnlock => 'Odblokuj';

  @override
  String get lockUnavailable =>
      'Ten telefon nie ma ustawionej blokady ekranu ani biometrii.';

  @override
  String get micStart => 'Mów';

  @override
  String get micStop => 'Zatrzymaj';

  @override
  String get micUnavailable =>
      'Rozpoznawanie mowy nie jest dostępne. Sprawdź zgodę na mikrofon.';

  @override
  String get calendarSetting => 'Kalendarz telefonu w planie dnia';

  @override
  String get calendarSettingHint =>
      'Asystent widzi zajęcia i spotkania z najbliższego tygodnia, gdy z nim piszesz. Tylko odczyt, nic nie zapisujemy.';

  @override
  String get calendarDenied =>
      'Brak zgody na kalendarz. Możesz ją dać w ustawieniach telefonu.';

  @override
  String get chatAiRequired =>
      'Rozmowa wymaga podłączenia AI, a apka działa teraz tylko na tym telefonie. Tekst możesz zapisać w Skrzynce.';

  @override
  String get chatEmptyLocal =>
      'Rozmowa i rozpoznawanie zdjęć wymagają podłączenia AI. Możesz tu coś wpisać i zapisać w Skrzynce, żeby nic nie przepadło.';

  @override
  String get chatSavedToInboxLocal => 'Zapisane w Skrzynce';

  @override
  String get welcomeLocal =>
      'Apka działa teraz tylko na tym telefonie: bez konta, bez internetu i bez AI. Wszystko wpisujesz i układasz samodzielnie.';

  @override
  String get localDataUnavailable =>
      'Nie udało się otworzyć danych na telefonie. Nic nie zostało usunięte.';

  @override
  String get tileToday => 'Na dziś';

  @override
  String get tileBareMinimum => 'Bare minimum';

  @override
  String get templateTasks => 'Zadania';

  @override
  String get templateShopping => 'Zakupy';

  @override
  String get templateIdeas => 'Pomysły';

  @override
  String get templatePantry => 'Lodówka';

  @override
  String get templateRoutines => 'Rutyny';

  @override
  String get templateEvents => 'Urodziny i wydarzenia';

  @override
  String get templateMetric => 'Pomiar z wykresem';

  @override
  String get templateSlider => 'Suwak 1–10';

  @override
  String get inboxTitle => 'Skrzynka';

  @override
  String inboxCount(int count) {
    return 'Skrzynka: $count';
  }

  @override
  String get inboxIntro =>
      'Dotknij wpisu, żeby zdecydować, co to jest i gdzie ma trafić.';

  @override
  String get inboxEmpty => 'Skrzynka jest pusta.';

  @override
  String get tileAdd => 'Dodaj kafelek';

  @override
  String get tileAddKind => 'Co ma być na kafelku?';

  @override
  String tileHiddenCount(int count) {
    return 'Schowane: $count';
  }

  @override
  String get tileHiddenTitle => 'Schowane kafelki';

  @override
  String get tileShow => 'Pokaż';

  @override
  String get tileDelete => 'Usuń kafelek';

  @override
  String tileDeleteTitle(String title) {
    return 'Usunąć „$title”?';
  }

  @override
  String tileDeleteBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Razem z nim zniknie $count pozycji.',
      few: 'Razem z nim znikną $count pozycje.',
      one: 'Razem z nim zniknie 1 pozycja.',
      zero: 'Kafelek jest pusty.',
    );
    return '$_temp0 Tego nie da się cofnąć. Jeśli wolisz zachować zawartość, schowaj kafelek.';
  }

  @override
  String get fieldUnit => 'Jednostka, np. kg';

  @override
  String get entryAdd => 'Dodaj';

  @override
  String get entryEdit => 'Edytuj';

  @override
  String entryAdded(String tile) {
    return 'Dodano do: $tile';
  }

  @override
  String get kindTask => 'Zadanie';

  @override
  String get kindReminder => 'Przypomnienie';

  @override
  String get kindShopping => 'Zakup';

  @override
  String get kindIdea => 'Pomysł';

  @override
  String get kindEvent => 'Wydarzenie';

  @override
  String get kindRoutine => 'Rutyna';

  @override
  String get kindProduct => 'Produkt w lodówce';

  @override
  String get kindMeasurement => 'Pomiar';

  @override
  String get fieldTile => 'Kafelek';

  @override
  String fieldNewTile(String name) {
    return 'Nowy: $name';
  }

  @override
  String fieldDay(String day) {
    return 'Dzień: $day';
  }

  @override
  String get fieldNoDay => 'Dzień: bez terminu';

  @override
  String get fieldPickDay => 'Wybierz dzień';

  @override
  String fieldHour(String time) {
    return 'Godzina: $time';
  }

  @override
  String get fieldNoHour => 'Bez godziny';

  @override
  String get fieldPickHour => 'Wybierz godzinę';

  @override
  String get fieldClear => 'Wyczyść';

  @override
  String get fieldYearly => 'Co roku, np. urodziny';

  @override
  String get eventRemindHint =>
      'Przypomnę 7 dni wcześniej, dzień wcześniej i w dniu wydarzenia.';

  @override
  String get fieldRepeat => 'Jak często';

  @override
  String get repeatDays => 'W wybrane dni';

  @override
  String get repeatDaysHint => 'Bez zaznaczenia: codziennie';

  @override
  String get repeatEvery => 'Co kilka dni';

  @override
  String get repeatWeek => 'Kilka razy w tygodniu';

  @override
  String repeatEveryValue(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: 'Co $days dni',
      one: 'Codziennie',
    );
    return '$_temp0';
  }

  @override
  String repeatWeekValue(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count razy w tygodniu',
      one: 'Raz w tygodniu',
    );
    return '$_temp0';
  }

  @override
  String get repeatWeekHint =>
      'Bez powiadomień: widzisz postęp, sam(a) wybierasz dni.';

  @override
  String get repeatOther => 'Obecny harmonogram zostaje bez zmian.';

  @override
  String get fieldLess => 'Mniej';

  @override
  String get fieldMore => 'Więcej';

  @override
  String get fieldPartOfDay => 'Pora dnia';

  @override
  String get partMorning => 'Rano';

  @override
  String get partAfternoon => 'Po południu';

  @override
  String get partEvening => 'Wieczorem';

  @override
  String get partHour => 'O godzinie';

  @override
  String get fieldBareMinimum => 'Bare minimum';

  @override
  String get fieldBareMinimumHint => 'To, co robisz nawet w gorszy dzień';

  @override
  String get fieldCategory => 'Rodzaj';

  @override
  String get categoryDairy => 'Nabiał';

  @override
  String get categoryBread => 'Pieczywo';

  @override
  String get categoryProduce => 'Warzywa i owoce';

  @override
  String get categoryMeat => 'Mięso i ryby';

  @override
  String get categoryDry => 'Suche i zapasy';

  @override
  String get categoryOther => 'Inne';

  @override
  String get fieldQuantity => 'Ile, np. 2 kartony';

  @override
  String get fieldValue => 'Wartość';

  @override
  String get fieldDetails => 'Pełna treść';

  @override
  String get detailsStayInInbox =>
      'Pełna treść notatki zostanie też w Skrzynce.';

  @override
  String get reminderPassed => 'Ta godzina już minęła.';

  @override
  String get localActionFailed =>
      'Nie udało się. Zamknij apkę, otwórz ją i spróbuj ponownie.';

  @override
  String get localSaveFailed =>
      'Nie udało się zapisać na telefonie. Sprawdź, czy jest wolne miejsce.';

  @override
  String get settingsDay => 'Dzień i przypomnienia';

  @override
  String get settingsDayStart => 'Pobudka';

  @override
  String get settingsEveningStart => 'Wieczór';

  @override
  String get settingsQuietFrom => 'Cisza nocna od';

  @override
  String get settingsQuietTo => 'Cisza nocna do';

  @override
  String get settingsDayHint =>
      'Przypomnienia bez podanej godziny omijają ciszę nocną. Te, którym ustawisz godzinę, przychodzą o niej zawsze.';

  @override
  String get settingsExportLocalHint =>
      'Zapisuje plik ze wszystkimi danymi w miejscu, które wybierzesz';

  @override
  String get settingsExportSaved => 'Plik zapisany';

  @override
  String get settingsWipe => 'Usuń wszystkie dane';

  @override
  String get settingsWipeTitle => 'Usunąć wszystkie dane z telefonu?';

  @override
  String get settingsWipeBody =>
      'Usuniemy kafelki, rzeczy, rutyny, pomiary, przypomnienia i zapamiętane fakty. Nie ma kopii na serwerze, więc tego nie da się cofnąć. Jeśli chcesz je zachować, najpierw pobierz dane do pliku.';

  @override
  String get memoryIntroLocal =>
      'Fakty o Tobie, które wpisujesz samodzielnie. Zostają na tym telefonie. Gdy podłączysz AI i przeniesiesz dane na konto, asystent będzie je dostawał przy każdej wiadomości.';

  @override
  String get memoryAdd => 'Dodaj fakt';

  @override
  String get memoryFactLabel => 'Fakt, np. „W środy pracuję z domu”';

  @override
  String get calendarSettingLocal => 'Kalendarz telefonu w „Na dziś”';

  @override
  String get calendarSettingHintLocal =>
      'Dzisiejsze wydarzenia z kalendarza widać po otwarciu kafelka „Na dziś”. Tylko odczyt, nic nie zapisujemy.';

  @override
  String get calendarToday => 'Z kalendarza telefonu';

  @override
  String get calendarTodayEmpty => 'Dziś nic w kalendarzu.';

  @override
  String get calendarAllDay => 'cały dzień';

  @override
  String get importTitle => 'Przenieść dane z tego telefonu na konto?';

  @override
  String importBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count rzeczy',
      one: '1 rzecz',
    );
    return 'Na telefonie są dane z trybu bez konta: $_temp0 razem z kafelkami. Po przeniesieniu będą na Twoim koncie, na serwerze. Kopię z telefonu usuniemy dopiero wtedy, gdy serwer przyjmie wszystko.';
  }

  @override
  String get importFactsNote =>
      'Jeśli zgodzisz się na AI, asystent zobaczy też fakty, które wpisujesz o sobie.';

  @override
  String get importStart => 'Przenieś';

  @override
  String get importLater => 'Nie teraz';

  @override
  String get importFailed =>
      'Nie udało się. Sprawdź połączenie i spróbuj ponownie. Dane na telefonie są bez zmian.';

  @override
  String get importSetting => 'Przenieś dane z trybu bez konta';

  @override
  String get importSettingHint =>
      'Dane sprzed zalogowania są nadal na tym telefonie';

  @override
  String get entryMoveNone => 'Nie ma innego kafelka na takie rzeczy.';

  @override
  String get signOutTitle => 'Wylogować się bez zapisania zmian?';

  @override
  String signOutBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count zmian nie dotarło',
      few: '$count zmiany nie dotarły',
      one: '1 zmiana nie dotarła',
    );
    return '$_temp0 jeszcze na serwer. Po wylogowaniu przepadną. Możesz poczekać na połączenie i spróbować później.';
  }

  @override
  String get signOutAnyway => 'Wyloguj mimo to';
}
