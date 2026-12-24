import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show GlobalMaterialLocalizations;
import 'package:intl/intl.dart' as intl;

import 'app_localizations_pl.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegates.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        ...GlobalMaterialLocalizations.delegates,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[Locale('pl')];

  /// Dashboard greeting, 4:00–11:59
  ///
  /// In pl, this message translates to:
  /// **'Dzień dobry'**
  String get greetingMorning;

  /// Dashboard greeting, 12:00–17:59
  ///
  /// In pl, this message translates to:
  /// **'Cześć'**
  String get greetingAfternoon;

  /// Dashboard greeting, 18:00–21:59
  ///
  /// In pl, this message translates to:
  /// **'Dobry wieczór'**
  String get greetingEvening;

  /// Dashboard greeting, 22:00–3:59
  ///
  /// In pl, this message translates to:
  /// **'Spokojnej nocy'**
  String get greetingNight;

  /// Hint of the quick-add field on the dashboard
  ///
  /// In pl, this message translates to:
  /// **'Wrzuć coś…'**
  String get quickAddHint;

  /// Floating button that opens the chat
  ///
  /// In pl, this message translates to:
  /// **'Rozmowa'**
  String get chatButton;

  /// Progress label, e.g. 3 z 5
  ///
  /// In pl, this message translates to:
  /// **'{done} z {total}'**
  String progressCount(int done, int total);

  /// No description provided for @progressPercent.
  ///
  /// In pl, this message translates to:
  /// **'{percent}%'**
  String progressPercent(int percent);

  /// Progress of a routine done N times a week (spec 9.1)
  ///
  /// In pl, this message translates to:
  /// **'{count} z {goal} w tym tygodniu'**
  String quotaProgress(int count, int goal);

  /// Hidden entries in a tile
  ///
  /// In pl, this message translates to:
  /// **'+{count} więcej'**
  String moreEntries(int count);

  /// No description provided for @nextUp.
  ///
  /// In pl, this message translates to:
  /// **'Następne: {text}'**
  String nextUp(String text);

  /// No description provided for @nextUpWithDuration.
  ///
  /// In pl, this message translates to:
  /// **'Następne: {text}, ~{minutes} min'**
  String nextUpWithDuration(String text, int minutes);

  /// No description provided for @countdownToday.
  ///
  /// In pl, this message translates to:
  /// **'{title} dziś'**
  String countdownToday(String title);

  /// No description provided for @countdownTomorrow.
  ///
  /// In pl, this message translates to:
  /// **'{title} jutro'**
  String countdownTomorrow(String title);

  /// No description provided for @countdownInDays.
  ///
  /// In pl, this message translates to:
  /// **'{title} za {days, plural, one{1 dzień} other{{days} dni}}'**
  String countdownInDays(String title, int days);

  /// No description provided for @tileDone.
  ///
  /// In pl, this message translates to:
  /// **'Ukończone ({count})'**
  String tileDone(int count);

  /// Screen-reader label of a pantry chip that is probably running out (spec 10.5). Never judge food safety.
  ///
  /// In pl, this message translates to:
  /// **'{name}, pewnie się kończy'**
  String pantryRunningOut(String name);

  /// No description provided for @tileEmpty.
  ///
  /// In pl, this message translates to:
  /// **'Na razie nic tu nie ma.'**
  String get tileEmpty;

  /// No description provided for @tileRename.
  ///
  /// In pl, this message translates to:
  /// **'Zmień nazwę'**
  String get tileRename;

  /// No description provided for @tileTint.
  ///
  /// In pl, this message translates to:
  /// **'Odcień'**
  String get tileTint;

  /// No description provided for @tileSize.
  ///
  /// In pl, this message translates to:
  /// **'Rozmiar'**
  String get tileSize;

  /// No description provided for @tileSizeSmall.
  ///
  /// In pl, this message translates to:
  /// **'Mały'**
  String get tileSizeSmall;

  /// No description provided for @tileSizeMedium.
  ///
  /// In pl, this message translates to:
  /// **'Średni'**
  String get tileSizeMedium;

  /// No description provided for @tileSizeLarge.
  ///
  /// In pl, this message translates to:
  /// **'Duży'**
  String get tileSizeLarge;

  /// No description provided for @tileMoveUp.
  ///
  /// In pl, this message translates to:
  /// **'Przesuń wyżej'**
  String get tileMoveUp;

  /// No description provided for @tileMoveDown.
  ///
  /// In pl, this message translates to:
  /// **'Przesuń niżej'**
  String get tileMoveDown;

  /// No description provided for @tileHide.
  ///
  /// In pl, this message translates to:
  /// **'Schowaj kafelek'**
  String get tileHide;

  /// No description provided for @entryRename.
  ///
  /// In pl, this message translates to:
  /// **'Zmień nazwę'**
  String get entryRename;

  /// No description provided for @entryMove.
  ///
  /// In pl, this message translates to:
  /// **'Przenieś do innego kafelka'**
  String get entryMove;

  /// No description provided for @entryDue.
  ///
  /// In pl, this message translates to:
  /// **'Zmień termin'**
  String get entryDue;

  /// No description provided for @entryNoDue.
  ///
  /// In pl, this message translates to:
  /// **'Bez terminu'**
  String get entryNoDue;

  /// No description provided for @entryDelete.
  ///
  /// In pl, this message translates to:
  /// **'Usuń'**
  String get entryDelete;

  /// No description provided for @entryDeleted.
  ///
  /// In pl, this message translates to:
  /// **'Usunięto: {label}'**
  String entryDeleted(String label);

  /// No description provided for @tileHidden.
  ///
  /// In pl, this message translates to:
  /// **'Schowano: {title}'**
  String tileHidden(String title);

  /// No description provided for @undo.
  ///
  /// In pl, this message translates to:
  /// **'Cofnij'**
  String get undo;

  /// No description provided for @save.
  ///
  /// In pl, this message translates to:
  /// **'Zapisz'**
  String get save;

  /// No description provided for @cancel.
  ///
  /// In pl, this message translates to:
  /// **'Anuluj'**
  String get cancel;

  /// No description provided for @nameLabel.
  ///
  /// In pl, this message translates to:
  /// **'Nazwa'**
  String get nameLabel;

  /// No description provided for @tintBlush.
  ///
  /// In pl, this message translates to:
  /// **'róż'**
  String get tintBlush;

  /// No description provided for @tintLavender.
  ///
  /// In pl, this message translates to:
  /// **'lawenda'**
  String get tintLavender;

  /// No description provided for @tintSky.
  ///
  /// In pl, this message translates to:
  /// **'błękit'**
  String get tintSky;

  /// No description provided for @tintSand.
  ///
  /// In pl, this message translates to:
  /// **'piasek'**
  String get tintSand;

  /// No description provided for @tintMint.
  ///
  /// In pl, this message translates to:
  /// **'mięta'**
  String get tintMint;

  /// No description provided for @tintCloud.
  ///
  /// In pl, this message translates to:
  /// **'chmurka'**
  String get tintCloud;

  /// No description provided for @settingsTitle.
  ///
  /// In pl, this message translates to:
  /// **'Ustawienia'**
  String get settingsTitle;

  /// No description provided for @settingsTheme.
  ///
  /// In pl, this message translates to:
  /// **'Motyw'**
  String get settingsTheme;

  /// No description provided for @themeSystem.
  ///
  /// In pl, this message translates to:
  /// **'Według systemu'**
  String get themeSystem;

  /// No description provided for @themePowder.
  ///
  /// In pl, this message translates to:
  /// **'Pudrowy'**
  String get themePowder;

  /// No description provided for @themeCool.
  ///
  /// In pl, this message translates to:
  /// **'Chłodny'**
  String get themeCool;

  /// No description provided for @themeWarm.
  ///
  /// In pl, this message translates to:
  /// **'Ciepły'**
  String get themeWarm;

  /// No description provided for @themeCute.
  ///
  /// In pl, this message translates to:
  /// **'Cute'**
  String get themeCute;

  /// No description provided for @themeDark.
  ///
  /// In pl, this message translates to:
  /// **'Ciemny'**
  String get themeDark;

  /// No description provided for @settingsReduceMotion.
  ///
  /// In pl, this message translates to:
  /// **'Ogranicz ruch'**
  String get settingsReduceMotion;

  /// No description provided for @settingsReduceMotionHint.
  ///
  /// In pl, this message translates to:
  /// **'Bez fizyki kafelków, tylko łagodne przejścia'**
  String get settingsReduceMotionHint;

  /// No description provided for @settingsHaptics.
  ///
  /// In pl, this message translates to:
  /// **'Wibracje'**
  String get settingsHaptics;

  /// No description provided for @settingsExactAlarms.
  ///
  /// In pl, this message translates to:
  /// **'Dokładne godziny przypomnień'**
  String get settingsExactAlarms;

  /// No description provided for @settingsExactAlarmsHint.
  ///
  /// In pl, this message translates to:
  /// **'Tylko dla przypomnień o godzinie, którą podasz wprost. Zwykle przychodzą z kilkuminutowym opóźnieniem.'**
  String get settingsExactAlarmsHint;

  /// No description provided for @physicsTuningTitle.
  ///
  /// In pl, this message translates to:
  /// **'Strojenie fizyki'**
  String get physicsTuningTitle;

  /// No description provided for @physicsTuningHint.
  ///
  /// In pl, this message translates to:
  /// **'Przytrzymaj i przesuń kafelek, by sprawdzić ustawienia'**
  String get physicsTuningHint;

  /// No description provided for @physicsPreview.
  ///
  /// In pl, this message translates to:
  /// **'Podgląd'**
  String get physicsPreview;

  /// No description provided for @physicsStiffness.
  ///
  /// In pl, this message translates to:
  /// **'Sztywność ścianek'**
  String get physicsStiffness;

  /// No description provided for @physicsDamping.
  ///
  /// In pl, this message translates to:
  /// **'Tłumienie'**
  String get physicsDamping;

  /// No description provided for @physicsNeighbor.
  ///
  /// In pl, this message translates to:
  /// **'Sztywność sąsiadów'**
  String get physicsNeighbor;

  /// No description provided for @physicsMaxDeform.
  ///
  /// In pl, this message translates to:
  /// **'Maksymalna deformacja'**
  String get physicsMaxDeform;

  /// No description provided for @physicsPressReach.
  ///
  /// In pl, this message translates to:
  /// **'Promień wgniecenia'**
  String get physicsPressReach;

  /// No description provided for @physicsPressDepth.
  ///
  /// In pl, this message translates to:
  /// **'Głębokość wgniecenia'**
  String get physicsPressDepth;

  /// No description provided for @physicsInertia.
  ///
  /// In pl, this message translates to:
  /// **'Siła bezwładności'**
  String get physicsInertia;

  /// No description provided for @physicsReset.
  ///
  /// In pl, this message translates to:
  /// **'Przywróć domyślne'**
  String get physicsReset;

  /// No description provided for @physicsCopy.
  ///
  /// In pl, this message translates to:
  /// **'Skopiuj wartości'**
  String get physicsCopy;

  /// No description provided for @physicsCopied.
  ///
  /// In pl, this message translates to:
  /// **'Skopiowano do schowka'**
  String get physicsCopied;

  /// Screen reader hint when a tile asks for attention
  ///
  /// In pl, this message translates to:
  /// **'Do sprawdzenia'**
  String get tileAttention;

  /// No description provided for @loginTitle.
  ///
  /// In pl, this message translates to:
  /// **'Zaloguj się'**
  String get loginTitle;

  /// No description provided for @loginSubtitle.
  ///
  /// In pl, this message translates to:
  /// **'Twój drugi mózg czeka. Wybierz, jak chcesz wejść.'**
  String get loginSubtitle;

  /// No description provided for @loginEmailLabel.
  ///
  /// In pl, this message translates to:
  /// **'E-mail'**
  String get loginEmailLabel;

  /// No description provided for @loginSendCode.
  ///
  /// In pl, this message translates to:
  /// **'Wyślij kod'**
  String get loginSendCode;

  /// No description provided for @loginCodeSent.
  ///
  /// In pl, this message translates to:
  /// **'Wysłaliśmy kod na {email}.'**
  String loginCodeSent(String email);

  /// No description provided for @loginCodeLabel.
  ///
  /// In pl, this message translates to:
  /// **'Kod z maila'**
  String get loginCodeLabel;

  /// No description provided for @loginVerify.
  ///
  /// In pl, this message translates to:
  /// **'Zaloguj'**
  String get loginVerify;

  /// No description provided for @loginChangeEmail.
  ///
  /// In pl, this message translates to:
  /// **'Zmień e-mail'**
  String get loginChangeEmail;

  /// No description provided for @loginGoogle.
  ///
  /// In pl, this message translates to:
  /// **'Kontynuuj z Google'**
  String get loginGoogle;

  /// No description provided for @loginApple.
  ///
  /// In pl, this message translates to:
  /// **'Kontynuuj z Apple'**
  String get loginApple;

  /// No description provided for @loginOr.
  ///
  /// In pl, this message translates to:
  /// **'albo'**
  String get loginOr;

  /// No description provided for @loginInvalidEmail.
  ///
  /// In pl, this message translates to:
  /// **'To nie wygląda na adres e-mail.'**
  String get loginInvalidEmail;

  /// No description provided for @loginError.
  ///
  /// In pl, this message translates to:
  /// **'Nie udało się zalogować. Spróbuj jeszcze raz.'**
  String get loginError;

  /// No description provided for @loginAdultNote.
  ///
  /// In pl, this message translates to:
  /// **'Aplikacja jest dla osób dorosłych.'**
  String get loginAdultNote;

  /// No description provided for @settingsSignOut.
  ///
  /// In pl, this message translates to:
  /// **'Wyloguj się'**
  String get settingsSignOut;

  /// No description provided for @consentTitle.
  ///
  /// In pl, this message translates to:
  /// **'Zanim porozmawiamy'**
  String get consentTitle;

  /// No description provided for @consentIntro.
  ///
  /// In pl, this message translates to:
  /// **'Rozmowę i szybkie wrzucanie obsługuje zewnętrzny model sztucznej inteligencji. Żeby to działało, musimy mu wysyłać część Twoich danych.'**
  String get consentIntro;

  /// No description provided for @consentWhatTitle.
  ///
  /// In pl, this message translates to:
  /// **'Co wysyłamy'**
  String get consentWhatTitle;

  /// No description provided for @consentWhat.
  ///
  /// In pl, this message translates to:
  /// **'Twoje wiadomości, wpisy z pola „Wrzuć coś…”, zdjęcia, które dodasz, oraz krótki opis Twoich kafelków, rutyn i zapamiętanych faktów.'**
  String get consentWhat;

  /// No description provided for @consentWhoTitle.
  ///
  /// In pl, this message translates to:
  /// **'Do kogo'**
  String get consentWhoTitle;

  /// No description provided for @consentWho.
  ///
  /// In pl, this message translates to:
  /// **'Do dostawcy modelu: {provider}. Dane nie służą do trenowania modelu.'**
  String consentWho(String provider);

  /// No description provided for @consentWhyTitle.
  ///
  /// In pl, this message translates to:
  /// **'Po co'**
  String get consentWhyTitle;

  /// No description provided for @consentWhy.
  ///
  /// In pl, this message translates to:
  /// **'Żeby zrozumieć, co mówisz, zapisać to we właściwym miejscu i napisać krótkie teksty na kafelkach.'**
  String get consentWhy;

  /// No description provided for @consentHealth.
  ///
  /// In pl, this message translates to:
  /// **'Jeśli sam(a) wpiszesz coś o zdrowiu (np. „weź leki”), to też trafi do modelu. Nie pytamy o diagnozy ani leki.'**
  String get consentHealth;

  /// No description provided for @consentWithdraw.
  ///
  /// In pl, this message translates to:
  /// **'Zgodę możesz w każdej chwili wycofać w Ustawieniach. Bez niej rozmowa nie działa, ale pulpit tak.'**
  String get consentWithdraw;

  /// No description provided for @consentCheckbox.
  ///
  /// In pl, this message translates to:
  /// **'Zgadzam się na wysyłanie tych danych, także treści o zdrowiu, jeśli je podam.'**
  String get consentCheckbox;

  /// No description provided for @consentAccept.
  ///
  /// In pl, this message translates to:
  /// **'Dalej'**
  String get consentAccept;

  /// No description provided for @consentLater.
  ///
  /// In pl, this message translates to:
  /// **'Nie teraz'**
  String get consentLater;

  /// No description provided for @settingsAiConsent.
  ///
  /// In pl, this message translates to:
  /// **'Zgoda na AI'**
  String get settingsAiConsent;

  /// No description provided for @settingsAiConsentOn.
  ///
  /// In pl, this message translates to:
  /// **'Rozmowa z AI jest włączona'**
  String get settingsAiConsentOn;

  /// No description provided for @settingsAiConsentOff.
  ///
  /// In pl, this message translates to:
  /// **'Bez zgody rozmowa z AI nie działa'**
  String get settingsAiConsentOff;

  /// Chat screen title; tells the user it is an AI (AI Act art. 50)
  ///
  /// In pl, this message translates to:
  /// **'Asystent AI'**
  String get chatTitle;

  /// Hint of the chat input
  ///
  /// In pl, this message translates to:
  /// **'Napisz, co masz w głowie…'**
  String get chatHint;

  /// Send button in the chat (screen reader label)
  ///
  /// In pl, this message translates to:
  /// **'Wyślij'**
  String get chatSend;

  /// Shown when the chat is empty
  ///
  /// In pl, this message translates to:
  /// **'Powiedz, co chcesz zapamiętać, a ja to zapiszę i przypomnę.'**
  String get chatEmpty;

  /// Shown while the assistant runs tools
  ///
  /// In pl, this message translates to:
  /// **'Zapisuję…'**
  String get chatSaving;

  /// Chat without network (spec 8.6)
  ///
  /// In pl, this message translates to:
  /// **'Brak połączenia — wrzuć to przez pulpit, posortuję później'**
  String get chatOffline;

  /// Start of the server's archive_tile confirmation question; the button then says confirmArchive (must match supabase/functions/_shared/tools.ts)
  ///
  /// In pl, this message translates to:
  /// **'Schować'**
  String get confirmArchiveQuestionStart;

  /// Start of the server's delete_records confirmation question; the button then says confirmDelete (must match tools.ts)
  ///
  /// In pl, this message translates to:
  /// **'Usunąć'**
  String get confirmDeleteQuestionStart;

  /// Canned chat answer in demo mode (no backend)
  ///
  /// In pl, this message translates to:
  /// **'Tryb demo: tu odpowie asystent AI. Połącz apkę z Supabase, żeby rozmawiać naprawdę.'**
  String get chatDemoReply;

  /// Chat offline or AI not answering: save the message as an inbox item (spec 1 pkt 6)
  ///
  /// In pl, this message translates to:
  /// **'Zapisz do Skrzynki'**
  String get chatSaveToInbox;

  /// After saving an unsent chat message to the inbox
  ///
  /// In pl, this message translates to:
  /// **'Zapisane w Skrzynce — posortuję, gdy wróci internet'**
  String get chatSavedToInbox;

  /// After saving a chat message the AI did not answer to the inbox (spec 1 pkt 6)
  ///
  /// In pl, this message translates to:
  /// **'Zapisane w Skrzynce — posortuję później'**
  String get chatSavedToInboxLater;

  /// Error rate_limited
  ///
  /// In pl, this message translates to:
  /// **'Za dużo wiadomości naraz. Spróbuj za chwilę.'**
  String get chatRateLimited;

  /// Error llm_unavailable and unknown errors
  ///
  /// In pl, this message translates to:
  /// **'Asystent jest chwilowo niedostępny.'**
  String get chatUnavailable;

  /// Error consent_required
  ///
  /// In pl, this message translates to:
  /// **'Bez zgody na AI czat nie działa. Możesz ją dać w Ustawieniach.'**
  String get chatConsentNeeded;

  /// Error unauthorized
  ///
  /// In pl, this message translates to:
  /// **'Sesja wygasła. Zaloguj się ponownie.'**
  String get chatSignedOut;

  /// Error invalid_input
  ///
  /// In pl, this message translates to:
  /// **'Tej wiadomości nie udało się wysłać.'**
  String get chatInvalid;

  /// Retry button under a failed answer
  ///
  /// In pl, this message translates to:
  /// **'Spróbuj ponownie'**
  String get chatRetry;

  /// Screen reader label of the user's messages
  ///
  /// In pl, this message translates to:
  /// **'Ty'**
  String get chatYou;

  /// Confirm button for hiding a tile
  ///
  /// In pl, this message translates to:
  /// **'Schowaj'**
  String get confirmArchive;

  /// Confirm button for deleting records
  ///
  /// In pl, this message translates to:
  /// **'Usuń'**
  String get confirmDelete;

  /// Generic confirm button
  ///
  /// In pl, this message translates to:
  /// **'Tak'**
  String get confirmYes;

  /// Reject button of a confirmation
  ///
  /// In pl, this message translates to:
  /// **'Zostaw'**
  String get confirmKeep;

  /// Tile sheet button that opens the chat about this tile (spec 4.6)
  ///
  /// In pl, this message translates to:
  /// **'Powiedz AI'**
  String get tileAskAi;

  /// Bar after a quick entry, with tile names
  ///
  /// In pl, this message translates to:
  /// **'Dodano do: {tiles}'**
  String quickAddedTo(String tiles);

  /// Bar after a quick entry saved without a tile
  ///
  /// In pl, this message translates to:
  /// **'Zapisano'**
  String get quickSaved;

  /// Bar after a quick entry saved unsorted (inbox, also offline)
  ///
  /// In pl, this message translates to:
  /// **'Zapisano — posortuję później'**
  String get quickSavedLater;

  /// Quick entry in demo mode without a backend
  ///
  /// In pl, this message translates to:
  /// **'W trybie demo wpisy się nie zapisują'**
  String get quickDemo;

  /// First question of the onboarding talk, shown by the app (spec 10.6)
  ///
  /// In pl, this message translates to:
  /// **'Cześć! Zadam kilka krótkich pytań, żeby ułożyć Twój pulpit. O czym najczęściej zapominasz?'**
  String get onboardingGreeting;

  /// Welcome screen title (spec 10.6, step 1)
  ///
  /// In pl, this message translates to:
  /// **'Cześć! Jak masz na imię?'**
  String get welcomeTitle;

  /// Welcome screen text
  ///
  /// In pl, this message translates to:
  /// **'Pomogę Ci pamiętać o rzeczach, żebyś nie musiał(a) trzymać wszystkiego w głowie.'**
  String get welcomeBody;

  /// Name field hint
  ///
  /// In pl, this message translates to:
  /// **'Imię'**
  String get welcomeNameHint;

  /// Welcome screen continue button
  ///
  /// In pl, this message translates to:
  /// **'Dalej'**
  String get welcomeNext;

  /// Skip the onboarding for now
  ///
  /// In pl, this message translates to:
  /// **'Pomiń na razie'**
  String get welcomeSkip;

  /// Report an AI answer (spec 12)
  ///
  /// In pl, this message translates to:
  /// **'Zgłoś'**
  String get chatReport;

  /// Report dialog title
  ///
  /// In pl, this message translates to:
  /// **'Co jest nie tak z odpowiedzią?'**
  String get chatReportTitle;

  /// Report reason: the answer missed the point
  ///
  /// In pl, this message translates to:
  /// **'Nietrafiona'**
  String get chatReportOffTarget;

  /// Report reason: inappropriate answer
  ///
  /// In pl, this message translates to:
  /// **'Niewłaściwa'**
  String get chatReportInappropriate;

  /// Shown after reporting an answer
  ///
  /// In pl, this message translates to:
  /// **'Dziękuję, zgłoszone'**
  String get chatReported;

  /// Shown once before the system notification permission dialog (spec 10.6)
  ///
  /// In pl, this message translates to:
  /// **'Żeby przypomnieć Ci „{title}”, potrzebuję zgody na powiadomienia.'**
  String notifPermissionWhy(String title);

  /// Button under the notification permission explanation
  ///
  /// In pl, this message translates to:
  /// **'Dalej'**
  String get notifPermissionContinue;

  /// Local notification for a morning routine or task
  ///
  /// In pl, this message translates to:
  /// **'Dziś rano: {what}'**
  String notifMorning(String what);

  /// Local notification for the afternoon
  ///
  /// In pl, this message translates to:
  /// **'Dziś po południu: {what}'**
  String notifAfternoon(String what);

  /// Local notification for the evening (spec 11 example)
  ///
  /// In pl, this message translates to:
  /// **'Dziś wieczór: {what}'**
  String notifEvening(String what);

  /// Several things joined into one morning notification
  ///
  /// In pl, this message translates to:
  /// **'{count} rzeczy na rano'**
  String notifGroupMorning(int count);

  /// Several things joined, afternoon
  ///
  /// In pl, this message translates to:
  /// **'{count} rzeczy na popołudnie'**
  String notifGroupAfternoon(int count);

  /// Several things joined, evening (spec 11)
  ///
  /// In pl, this message translates to:
  /// **'{count} rzeczy na wieczór'**
  String notifGroupEvening(int count);

  /// Several things at one exact time
  ///
  /// In pl, this message translates to:
  /// **'{count} rzeczy o {time}'**
  String notifGroupAt(int count, String time);

  /// Notification title when content is hidden (spec 11)
  ///
  /// In pl, this message translates to:
  /// **'Masz przypomnienie'**
  String get notifHidden;

  /// Android notification channel name
  ///
  /// In pl, this message translates to:
  /// **'Przypomnienia'**
  String get notifChannel;

  /// Notification action (spec 11)
  ///
  /// In pl, this message translates to:
  /// **'Zrobione'**
  String get notifActionDone;

  /// Notification action (spec 11)
  ///
  /// In pl, this message translates to:
  /// **'Za godzinę'**
  String get notifActionLater;

  /// Notification action (spec 11)
  ///
  /// In pl, this message translates to:
  /// **'Jutro'**
  String get notifActionTomorrow;

  /// Settings section (spec 12)
  ///
  /// In pl, this message translates to:
  /// **'Prywatność i dane'**
  String get settingsPrivacy;

  /// Settings switch (spec 11)
  ///
  /// In pl, this message translates to:
  /// **'Ukryj treść powiadomień'**
  String get settingsHideContent;

  /// Hint under the switch
  ///
  /// In pl, this message translates to:
  /// **'Na ekranie blokady tylko „Masz przypomnienie”'**
  String get settingsHideContentHint;

  /// Export all data (spec 12)
  ///
  /// In pl, this message translates to:
  /// **'Pobierz moje dane'**
  String get settingsExport;

  /// Export dialog text
  ///
  /// In pl, this message translates to:
  /// **'Plik z Twoimi danymi jest gotowy. Link działa 15 minut.'**
  String get settingsExportReady;

  /// Open the export link
  ///
  /// In pl, this message translates to:
  /// **'Otwórz'**
  String get settingsExportOpen;

  /// Copy the export link
  ///
  /// In pl, this message translates to:
  /// **'Kopiuj link'**
  String get settingsCopyLink;

  /// Privacy settings: delete uploaded fridge photos now (otherwise removed after 30 days, spec 12).
  ///
  /// In pl, this message translates to:
  /// **'Usuń zdjęcia lodówki'**
  String get settingsDeletePhotos;

  /// No description provided for @settingsDeletePhotosHint.
  ///
  /// In pl, this message translates to:
  /// **'Same znikają po 30 dniach. Produkty w spiżarni zostają.'**
  String get settingsDeletePhotosHint;

  /// No description provided for @settingsDeletePhotosDone.
  ///
  /// In pl, this message translates to:
  /// **'Zdjęcia usunięte'**
  String get settingsDeletePhotosDone;

  /// Delete chat history (spec 12)
  ///
  /// In pl, this message translates to:
  /// **'Usuń historię chatu'**
  String get settingsClearChat;

  /// After deleting chat history
  ///
  /// In pl, this message translates to:
  /// **'Historia chatu usunięta'**
  String get settingsClearChatDone;

  /// Link to the privacy policy
  ///
  /// In pl, this message translates to:
  /// **'Polityka prywatności'**
  String get settingsPrivacyPolicy;

  /// Delete the account (spec 12, store rules)
  ///
  /// In pl, this message translates to:
  /// **'Usuń konto'**
  String get settingsDeleteAccount;

  /// Delete confirmation title
  ///
  /// In pl, this message translates to:
  /// **'Usunąć konto i wszystkie dane?'**
  String get settingsDeleteTitle;

  /// Delete confirmation text
  ///
  /// In pl, this message translates to:
  /// **'Usuniemy kafelki, rzeczy, rutyny, rozmowy i zapamiętane fakty. Tego nie da się cofnąć.'**
  String get settingsDeleteBody;

  /// Delete confirmation button
  ///
  /// In pl, this message translates to:
  /// **'Usuń na zawsze'**
  String get settingsDeleteConfirm;

  /// Account action failed
  ///
  /// In pl, this message translates to:
  /// **'Nie udało się. Sprawdź połączenie i spróbuj ponownie.'**
  String get settingsActionFailed;

  /// No description provided for @chartEmpty.
  ///
  /// In pl, this message translates to:
  /// **'Pierwszy pomiar pojawi się tu po zapisaniu.'**
  String get chartEmpty;

  /// No description provided for @chartPoint.
  ///
  /// In pl, this message translates to:
  /// **'{value} · {date}'**
  String chartPoint(String value, String date);

  /// No description provided for @chartDeletePoint.
  ///
  /// In pl, this message translates to:
  /// **'Usuń pomiar'**
  String get chartDeletePoint;

  /// No description provided for @chartPointDeleted.
  ///
  /// In pl, this message translates to:
  /// **'Usunięto pomiar'**
  String get chartPointDeleted;

  /// No description provided for @chartValue.
  ///
  /// In pl, this message translates to:
  /// **'{label}: {value}'**
  String chartValue(String label, String value);

  /// No description provided for @chartChangeUp.
  ///
  /// In pl, this message translates to:
  /// **'{label}: {value}, o {diff} więcej niż {weeks, plural, one{tydzień} few{{weeks} tygodnie} other{{weeks} tygodni}} temu'**
  String chartChangeUp(String label, String value, String diff, int weeks);

  /// No description provided for @chartChangeDown.
  ///
  /// In pl, this message translates to:
  /// **'{label}: {value}, o {diff} mniej niż {weeks, plural, one{tydzień} few{{weeks} tygodnie} other{{weeks} tygodni}} temu'**
  String chartChangeDown(String label, String value, String diff, int weeks);

  /// No description provided for @chartChangeSame.
  ///
  /// In pl, this message translates to:
  /// **'{label}: {value}, tyle samo co {weeks, plural, one{tydzień} few{{weeks} tygodnie} other{{weeks} tygodni}} temu'**
  String chartChangeSame(String label, String value, String diff, int weeks);

  /// No description provided for @chartForecast.
  ///
  /// In pl, this message translates to:
  /// **'przy tym tempie {value} za 4 tygodnie'**
  String chartForecast(String value);

  /// No description provided for @weekBarsDays.
  ///
  /// In pl, this message translates to:
  /// **'{count, plural, one{1 dzień} other{{count} dni}} w tygodniu'**
  String weekBarsDays(int count);

  /// No description provided for @statStreak.
  ///
  /// In pl, this message translates to:
  /// **'{count} dni z rzędu'**
  String statStreak(int count);

  /// No description provided for @statOfLast7.
  ///
  /// In pl, this message translates to:
  /// **'{count} z ostatnich 7 dni'**
  String statOfLast7(int count);

  /// No description provided for @chatPhoto.
  ///
  /// In pl, this message translates to:
  /// **'Dodaj zdjęcie'**
  String get chatPhoto;

  /// No description provided for @chatPhotoCamera.
  ///
  /// In pl, this message translates to:
  /// **'Zrób zdjęcie'**
  String get chatPhotoCamera;

  /// No description provided for @chatPhotoGallery.
  ///
  /// In pl, this message translates to:
  /// **'Wybierz z galerii'**
  String get chatPhotoGallery;

  /// No description provided for @chatPhotoFailed.
  ///
  /// In pl, this message translates to:
  /// **'Nie udało się wysłać zdjęcia. Spróbuj jeszcze raz.'**
  String get chatPhotoFailed;

  /// No description provided for @chatPhotoLabel.
  ///
  /// In pl, this message translates to:
  /// **'Zdjęcie'**
  String get chatPhotoLabel;

  /// No description provided for @memoryTitle.
  ///
  /// In pl, this message translates to:
  /// **'Co o mnie pamiętasz'**
  String get memoryTitle;

  /// No description provided for @memoryIntro.
  ///
  /// In pl, this message translates to:
  /// **'To fakty, które asystent AI zapamiętał z rozmów. Dostaje je przy każdej wiadomości. Usuń te, których nie chcesz.'**
  String get memoryIntro;

  /// No description provided for @memoryEmpty.
  ///
  /// In pl, this message translates to:
  /// **'Na razie nic tu nie ma.'**
  String get memoryEmpty;

  /// No description provided for @memoryLoadFailed.
  ///
  /// In pl, this message translates to:
  /// **'Nie udało się wczytać. Sprawdź połączenie.'**
  String get memoryLoadFailed;

  /// No description provided for @memoryRetry.
  ///
  /// In pl, this message translates to:
  /// **'Spróbuj ponownie'**
  String get memoryRetry;

  /// No description provided for @memoryDelete.
  ///
  /// In pl, this message translates to:
  /// **'Usuń'**
  String get memoryDelete;

  /// No description provided for @memoryDeleteTitle.
  ///
  /// In pl, this message translates to:
  /// **'Usunąć ten fakt?'**
  String get memoryDeleteTitle;

  /// No description provided for @memoryDeleted.
  ///
  /// In pl, this message translates to:
  /// **'Usunięte'**
  String get memoryDeleted;

  /// No description provided for @lockSetting.
  ///
  /// In pl, this message translates to:
  /// **'Blokada biometrią'**
  String get lockSetting;

  /// No description provided for @lockSettingHint.
  ///
  /// In pl, this message translates to:
  /// **'Odcisk palca, twarz albo kod telefonu przy otwieraniu apki'**
  String get lockSettingHint;

  /// No description provided for @lockReason.
  ///
  /// In pl, this message translates to:
  /// **'Odblokuj Second Brain'**
  String get lockReason;

  /// No description provided for @lockTitle.
  ///
  /// In pl, this message translates to:
  /// **'Apka jest zablokowana'**
  String get lockTitle;

  /// No description provided for @lockUnlock.
  ///
  /// In pl, this message translates to:
  /// **'Odblokuj'**
  String get lockUnlock;

  /// No description provided for @lockUnavailable.
  ///
  /// In pl, this message translates to:
  /// **'Ten telefon nie ma ustawionej blokady ekranu ani biometrii.'**
  String get lockUnavailable;

  /// No description provided for @micStart.
  ///
  /// In pl, this message translates to:
  /// **'Mów'**
  String get micStart;

  /// No description provided for @micStop.
  ///
  /// In pl, this message translates to:
  /// **'Zatrzymaj'**
  String get micStop;

  /// No description provided for @micUnavailable.
  ///
  /// In pl, this message translates to:
  /// **'Rozpoznawanie mowy nie jest dostępne. Sprawdź zgodę na mikrofon.'**
  String get micUnavailable;

  /// No description provided for @calendarSetting.
  ///
  /// In pl, this message translates to:
  /// **'Kalendarz telefonu w planie dnia'**
  String get calendarSetting;

  /// No description provided for @calendarSettingHint.
  ///
  /// In pl, this message translates to:
  /// **'Asystent widzi zajęcia i spotkania z najbliższego tygodnia, gdy z nim piszesz. Tylko odczyt, nic nie zapisujemy.'**
  String get calendarSettingHint;

  /// No description provided for @calendarDenied.
  ///
  /// In pl, this message translates to:
  /// **'Brak zgody na kalendarz. Możesz ją dać w ustawieniach telefonu.'**
  String get calendarDenied;

  /// Local mode: there is no AI to answer
  ///
  /// In pl, this message translates to:
  /// **'Rozmowa wymaga podłączenia AI, a apka działa teraz tylko na tym telefonie. Tekst możesz zapisać w Skrzynce.'**
  String get chatAiRequired;

  /// Local mode: empty chat
  ///
  /// In pl, this message translates to:
  /// **'Rozmowa i rozpoznawanie zdjęć wymagają podłączenia AI. Możesz tu coś wpisać i zapisać w Skrzynce, żeby nic nie przepadło.'**
  String get chatEmptyLocal;

  /// Local mode: after saving a chat text to the inbox
  ///
  /// In pl, this message translates to:
  /// **'Zapisane w Skrzynce'**
  String get chatSavedToInboxLocal;

  /// Local mode: note on the welcome screen
  ///
  /// In pl, this message translates to:
  /// **'Apka działa teraz tylko na tym telefonie: bez konta, bez internetu i bez AI. Wszystko wpisujesz i układasz samodzielnie.'**
  String get welcomeLocal;

  /// Local mode: the database file cannot be opened
  ///
  /// In pl, this message translates to:
  /// **'Nie udało się otworzyć danych na telefonie. Nic nie zostało usunięte.'**
  String get localDataUnavailable;

  /// Local mode: title of the fixed tile, same as handle_new_user
  ///
  /// In pl, this message translates to:
  /// **'Na dziś'**
  String get tileToday;

  /// Local mode: title of the fixed tile, same as handle_new_user
  ///
  /// In pl, this message translates to:
  /// **'Bare minimum'**
  String get tileBareMinimum;

  /// Local mode: kind and default name of a new tile
  ///
  /// In pl, this message translates to:
  /// **'Zadania'**
  String get templateTasks;

  /// Local mode: kind and default name of a new tile
  ///
  /// In pl, this message translates to:
  /// **'Zakupy'**
  String get templateShopping;

  /// Local mode: kind and default name of a new tile
  ///
  /// In pl, this message translates to:
  /// **'Pomysły'**
  String get templateIdeas;

  /// Local mode: kind and default name of a new tile
  ///
  /// In pl, this message translates to:
  /// **'Lodówka'**
  String get templatePantry;

  /// Local mode: kind and default name of a new tile
  ///
  /// In pl, this message translates to:
  /// **'Rutyny'**
  String get templateRoutines;

  /// Local mode: kind and default name of a new tile
  ///
  /// In pl, this message translates to:
  /// **'Urodziny i wydarzenia'**
  String get templateEvents;

  /// Local mode: kind of a new tile (weight, squats)
  ///
  /// In pl, this message translates to:
  /// **'Pomiar z wykresem'**
  String get templateMetric;

  /// Local mode: kind of a new tile (energy, mood)
  ///
  /// In pl, this message translates to:
  /// **'Suwak 1–10'**
  String get templateSlider;

  /// Local mode: list of unsorted entries
  ///
  /// In pl, this message translates to:
  /// **'Skrzynka'**
  String get inboxTitle;

  /// Local mode: button on the dashboard
  ///
  /// In pl, this message translates to:
  /// **'Skrzynka: {count}'**
  String inboxCount(int count);

  /// Local mode: hint in the inbox
  ///
  /// In pl, this message translates to:
  /// **'Dotknij wpisu, żeby zdecydować, co to jest i gdzie ma trafić.'**
  String get inboxIntro;

  /// Local mode: nothing to sort
  ///
  /// In pl, this message translates to:
  /// **'Skrzynka jest pusta.'**
  String get inboxEmpty;

  /// Local mode: button under the tiles and form title
  ///
  /// In pl, this message translates to:
  /// **'Dodaj kafelek'**
  String get tileAdd;

  /// Local mode: step 1 of a new tile
  ///
  /// In pl, this message translates to:
  /// **'Co ma być na kafelku?'**
  String get tileAddKind;

  /// Local mode: button that lists hidden tiles
  ///
  /// In pl, this message translates to:
  /// **'Schowane: {count}'**
  String tileHiddenCount(int count);

  /// Local mode: list of hidden tiles
  ///
  /// In pl, this message translates to:
  /// **'Schowane kafelki'**
  String get tileHiddenTitle;

  /// Local mode: shows a hidden tile again
  ///
  /// In pl, this message translates to:
  /// **'Pokaż'**
  String get tileShow;

  /// Local mode: deletes a tile for good
  ///
  /// In pl, this message translates to:
  /// **'Usuń kafelek'**
  String get tileDelete;

  /// Local mode: confirmation
  ///
  /// In pl, this message translates to:
  /// **'Usunąć „{title}”?'**
  String tileDeleteTitle(String title);

  /// Local mode: confirmation text
  ///
  /// In pl, this message translates to:
  /// **'{count, plural, =0{Kafelek jest pusty.} one{Razem z nim zniknie 1 pozycja.} few{Razem z nim znikną {count} pozycje.} other{Razem z nim zniknie {count} pozycji.}} Tego nie da się cofnąć. Jeśli wolisz zachować zawartość, schowaj kafelek.'**
  String tileDeleteBody(int count);

  /// Local mode: unit of a metric
  ///
  /// In pl, this message translates to:
  /// **'Jednostka, np. kg'**
  String get fieldUnit;

  /// Local mode: button in the tile view
  ///
  /// In pl, this message translates to:
  /// **'Dodaj'**
  String get entryAdd;

  /// Local mode: menu of an entry
  ///
  /// In pl, this message translates to:
  /// **'Edytuj'**
  String get entryEdit;

  /// Local mode: bar after adding by hand
  ///
  /// In pl, this message translates to:
  /// **'Dodano do: {tile}'**
  String entryAdded(String tile);

  /// Local mode: kind of an entry
  ///
  /// In pl, this message translates to:
  /// **'Zadanie'**
  String get kindTask;

  /// Local mode: kind of an entry (day and hour)
  ///
  /// In pl, this message translates to:
  /// **'Przypomnienie'**
  String get kindReminder;

  /// Local mode: kind of an entry
  ///
  /// In pl, this message translates to:
  /// **'Zakup'**
  String get kindShopping;

  /// Local mode: kind of an entry
  ///
  /// In pl, this message translates to:
  /// **'Pomysł'**
  String get kindIdea;

  /// Local mode: kind of an entry
  ///
  /// In pl, this message translates to:
  /// **'Wydarzenie'**
  String get kindEvent;

  /// Local mode: kind of an entry
  ///
  /// In pl, this message translates to:
  /// **'Rutyna'**
  String get kindRoutine;

  /// Local mode: kind of an entry
  ///
  /// In pl, this message translates to:
  /// **'Produkt w lodówce'**
  String get kindProduct;

  /// Local mode: kind of an entry
  ///
  /// In pl, this message translates to:
  /// **'Pomiar'**
  String get kindMeasurement;

  /// Local mode: which tile an entry goes to
  ///
  /// In pl, this message translates to:
  /// **'Kafelek'**
  String get fieldTile;

  /// Local mode: a tile will be created
  ///
  /// In pl, this message translates to:
  /// **'Nowy: {name}'**
  String fieldNewTile(String name);

  /// Local mode: date button
  ///
  /// In pl, this message translates to:
  /// **'Dzień: {day}'**
  String fieldDay(String day);

  /// Local mode: date button without a date
  ///
  /// In pl, this message translates to:
  /// **'Dzień: bez terminu'**
  String get fieldNoDay;

  /// Local mode: date button when a date is required
  ///
  /// In pl, this message translates to:
  /// **'Wybierz dzień'**
  String get fieldPickDay;

  /// Local mode: time button
  ///
  /// In pl, this message translates to:
  /// **'Godzina: {time}'**
  String fieldHour(String time);

  /// Local mode: time button without a time
  ///
  /// In pl, this message translates to:
  /// **'Bez godziny'**
  String get fieldNoHour;

  /// Local mode: time button when a time is required
  ///
  /// In pl, this message translates to:
  /// **'Wybierz godzinę'**
  String get fieldPickHour;

  /// Local mode: clears a date or time (screen reader)
  ///
  /// In pl, this message translates to:
  /// **'Wyczyść'**
  String get fieldClear;

  /// Local mode: yearly event switch
  ///
  /// In pl, this message translates to:
  /// **'Co roku, np. urodziny'**
  String get fieldYearly;

  /// Local mode: note under an event
  ///
  /// In pl, this message translates to:
  /// **'Przypomnę 7 dni wcześniej, dzień wcześniej i w dniu wydarzenia.'**
  String get eventRemindHint;

  /// Local mode: schedule of a routine
  ///
  /// In pl, this message translates to:
  /// **'Jak często'**
  String get fieldRepeat;

  /// Local mode: weekdays, none picked = every day
  ///
  /// In pl, this message translates to:
  /// **'W wybrane dni'**
  String get repeatDays;

  /// Local mode: hint under weekdays
  ///
  /// In pl, this message translates to:
  /// **'Bez zaznaczenia: codziennie'**
  String get repeatDaysHint;

  /// Local mode: interval routine
  ///
  /// In pl, this message translates to:
  /// **'Co kilka dni'**
  String get repeatEvery;

  /// Local mode: quota routine
  ///
  /// In pl, this message translates to:
  /// **'Kilka razy w tygodniu'**
  String get repeatWeek;

  /// Local mode: interval value
  ///
  /// In pl, this message translates to:
  /// **'{days, plural, one{Codziennie} other{Co {days} dni}}'**
  String repeatEveryValue(int days);

  /// Local mode: quota value
  ///
  /// In pl, this message translates to:
  /// **'{count, plural, one{Raz w tygodniu} other{{count} razy w tygodniu}}'**
  String repeatWeekValue(int count);

  /// Local mode: quota routines do not notify (9.1)
  ///
  /// In pl, this message translates to:
  /// **'Bez powiadomień: widzisz postęp, sam(a) wybierasz dni.'**
  String get repeatWeekHint;

  /// Local mode: a schedule the form cannot show
  ///
  /// In pl, this message translates to:
  /// **'Obecny harmonogram zostaje bez zmian.'**
  String get repeatOther;

  /// Local mode: minus button (screen reader)
  ///
  /// In pl, this message translates to:
  /// **'Mniej'**
  String get fieldLess;

  /// Local mode: plus button (screen reader)
  ///
  /// In pl, this message translates to:
  /// **'Więcej'**
  String get fieldMore;

  /// Local mode: time of a routine
  ///
  /// In pl, this message translates to:
  /// **'Pora dnia'**
  String get fieldPartOfDay;

  /// Local mode: part of the day
  ///
  /// In pl, this message translates to:
  /// **'Rano'**
  String get partMorning;

  /// Local mode: part of the day
  ///
  /// In pl, this message translates to:
  /// **'Po południu'**
  String get partAfternoon;

  /// Local mode: part of the day
  ///
  /// In pl, this message translates to:
  /// **'Wieczorem'**
  String get partEvening;

  /// Local mode: an exact hour
  ///
  /// In pl, this message translates to:
  /// **'O godzinie'**
  String get partHour;

  /// Local mode: routine of the bare minimum tile
  ///
  /// In pl, this message translates to:
  /// **'Bare minimum'**
  String get fieldBareMinimum;

  /// Local mode: hint under the switch
  ///
  /// In pl, this message translates to:
  /// **'To, co robisz nawet w gorszy dzień'**
  String get fieldBareMinimumHint;

  /// Local mode: product category
  ///
  /// In pl, this message translates to:
  /// **'Rodzaj'**
  String get fieldCategory;

  /// Local mode: product category
  ///
  /// In pl, this message translates to:
  /// **'Nabiał'**
  String get categoryDairy;

  /// Local mode: product category
  ///
  /// In pl, this message translates to:
  /// **'Pieczywo'**
  String get categoryBread;

  /// Local mode: product category
  ///
  /// In pl, this message translates to:
  /// **'Warzywa i owoce'**
  String get categoryProduce;

  /// Local mode: product category
  ///
  /// In pl, this message translates to:
  /// **'Mięso i ryby'**
  String get categoryMeat;

  /// Local mode: product category
  ///
  /// In pl, this message translates to:
  /// **'Suche i zapasy'**
  String get categoryDry;

  /// Local mode: product category
  ///
  /// In pl, this message translates to:
  /// **'Inne'**
  String get categoryOther;

  /// Local mode: product quantity
  ///
  /// In pl, this message translates to:
  /// **'Ile, np. 2 kartony'**
  String get fieldQuantity;

  /// Local mode: value of a measurement
  ///
  /// In pl, this message translates to:
  /// **'Wartość'**
  String get fieldValue;

  /// Local mode: the whole text of a long note
  ///
  /// In pl, this message translates to:
  /// **'Pełna treść'**
  String get fieldDetails;

  /// Local mode: a long note becomes an event, routine or product
  ///
  /// In pl, this message translates to:
  /// **'Pełna treść notatki zostanie też w Skrzynce.'**
  String get detailsStayInInbox;

  /// Local mode: the chosen day and hour are in the past
  ///
  /// In pl, this message translates to:
  /// **'Ta godzina już minęła.'**
  String get reminderPassed;

  /// Local mode: a delete failed (no server involved)
  ///
  /// In pl, this message translates to:
  /// **'Nie udało się. Zamknij apkę, otwórz ją i spróbuj ponownie.'**
  String get localActionFailed;

  /// Local mode: a write failed
  ///
  /// In pl, this message translates to:
  /// **'Nie udało się zapisać na telefonie. Sprawdź, czy jest wolne miejsce.'**
  String get localSaveFailed;

  /// Local mode: settings section
  ///
  /// In pl, this message translates to:
  /// **'Dzień i przypomnienia'**
  String get settingsDay;

  /// Local mode: profiles.day_start; morning reminders come 30 min later
  ///
  /// In pl, this message translates to:
  /// **'Pobudka'**
  String get settingsDayStart;

  /// Local mode: profiles.evening_start
  ///
  /// In pl, this message translates to:
  /// **'Wieczór'**
  String get settingsEveningStart;

  /// Local mode: profiles.quiet_from
  ///
  /// In pl, this message translates to:
  /// **'Cisza nocna od'**
  String get settingsQuietFrom;

  /// Local mode: profiles.quiet_to
  ///
  /// In pl, this message translates to:
  /// **'Cisza nocna do'**
  String get settingsQuietTo;

  /// Local mode: note under the hours
  ///
  /// In pl, this message translates to:
  /// **'Przypomnienia bez podanej godziny omijają ciszę nocną. Te, którym ustawisz godzinę, przychodzą o niej zawsze.'**
  String get settingsDayHint;

  /// Local mode: hint under the export
  ///
  /// In pl, this message translates to:
  /// **'Zapisuje plik ze wszystkimi danymi w miejscu, które wybierzesz'**
  String get settingsExportLocalHint;

  /// Local mode: after the export
  ///
  /// In pl, this message translates to:
  /// **'Plik zapisany'**
  String get settingsExportSaved;

  /// Local mode: deletes everything on the phone
  ///
  /// In pl, this message translates to:
  /// **'Usuń wszystkie dane'**
  String get settingsWipe;

  /// Local mode: confirmation title
  ///
  /// In pl, this message translates to:
  /// **'Usunąć wszystkie dane z telefonu?'**
  String get settingsWipeTitle;

  /// Local mode: confirmation text
  ///
  /// In pl, this message translates to:
  /// **'Usuniemy kafelki, rzeczy, rutyny, pomiary, przypomnienia i zapamiętane fakty. Nie ma kopii na serwerze, więc tego nie da się cofnąć. Jeśli chcesz je zachować, najpierw pobierz dane do pliku.'**
  String get settingsWipeBody;

  /// Local mode: intro of the facts screen
  ///
  /// In pl, this message translates to:
  /// **'Fakty o Tobie, które wpisujesz samodzielnie. Zostają na tym telefonie. Gdy podłączysz AI i przeniesiesz dane na konto, asystent będzie je dostawał przy każdej wiadomości.'**
  String get memoryIntroLocal;

  /// Local mode: button and dialog title
  ///
  /// In pl, this message translates to:
  /// **'Dodaj fakt'**
  String get memoryAdd;

  /// Local mode: field label
  ///
  /// In pl, this message translates to:
  /// **'Fakt, np. „W środy pracuję z domu”'**
  String get memoryFactLabel;

  /// Local mode: calendar switch
  ///
  /// In pl, this message translates to:
  /// **'Kalendarz telefonu w „Na dziś”'**
  String get calendarSettingLocal;

  /// Local mode: calendar switch hint
  ///
  /// In pl, this message translates to:
  /// **'Dzisiejsze wydarzenia z kalendarza widać po otwarciu kafelka „Na dziś”. Tylko odczyt, nic nie zapisujemy.'**
  String get calendarSettingHintLocal;

  /// Local mode: list in the view of the today tile
  ///
  /// In pl, this message translates to:
  /// **'Z kalendarza telefonu'**
  String get calendarToday;

  /// Local mode: no events today
  ///
  /// In pl, this message translates to:
  /// **'Dziś nic w kalendarzu.'**
  String get calendarTodayEmpty;

  /// Local mode: an all-day event
  ///
  /// In pl, this message translates to:
  /// **'cały dzień'**
  String get calendarAllDay;

  /// After the first sign-in: data of local mode was found
  ///
  /// In pl, this message translates to:
  /// **'Przenieść dane z tego telefonu na konto?'**
  String get importTitle;

  /// After the first sign-in: what moving does
  ///
  /// In pl, this message translates to:
  /// **'Na telefonie są dane z trybu bez konta: {count, plural, one{1 rzecz} other{{count} rzeczy}} razem z kafelkami. Po przeniesieniu będą na Twoim koncie, na serwerze. Kopię z telefonu usuniemy dopiero wtedy, gdy serwer przyjmie wszystko.'**
  String importBody(int count);

  /// After the first sign-in: note about facts and AI
  ///
  /// In pl, this message translates to:
  /// **'Jeśli zgodzisz się na AI, asystent zobaczy też fakty, które wpisujesz o sobie.'**
  String get importFactsNote;

  /// Moves the data
  ///
  /// In pl, this message translates to:
  /// **'Przenieś'**
  String get importStart;

  /// Keeps the data on the phone; available in Settings
  ///
  /// In pl, this message translates to:
  /// **'Nie teraz'**
  String get importLater;

  /// Moving failed before anything was queued
  ///
  /// In pl, this message translates to:
  /// **'Nie udało się. Sprawdź połączenie i spróbuj ponownie. Dane na telefonie są bez zmian.'**
  String get importFailed;

  /// Settings entry while local data is still on the phone
  ///
  /// In pl, this message translates to:
  /// **'Przenieś dane z trybu bez konta'**
  String get importSetting;

  /// Hint under the settings entry
  ///
  /// In pl, this message translates to:
  /// **'Dane sprzed zalogowania są nadal na tym telefonie'**
  String get importSettingHint;

  /// Moving an entry: no tile could show it
  ///
  /// In pl, this message translates to:
  /// **'Nie ma innego kafelka na takie rzeczy.'**
  String get entryMoveNone;

  /// Signing out with changes that did not reach the server
  ///
  /// In pl, this message translates to:
  /// **'Wylogować się bez zapisania zmian?'**
  String get signOutTitle;

  /// Signing out with changes that did not reach the server
  ///
  /// In pl, this message translates to:
  /// **'{count, plural, one{1 zmiana nie dotarła} few{{count} zmiany nie dotarły} other{{count} zmian nie dotarło}} jeszcze na serwer. Po wylogowaniu przepadną. Możesz poczekać na połączenie i spróbować później.'**
  String signOutBody(int count);

  /// Signs out and loses the unsent changes
  ///
  /// In pl, this message translates to:
  /// **'Wyloguj mimo to'**
  String get signOutAnyway;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['pl'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'pl':
      return AppLocalizationsPl();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
