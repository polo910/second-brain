# Beta i publikacja (spec 12, 13 — etap 5)

Stan na 2026-12-06: nic nie było wysyłane do sklepów. Kod jest gotowy do pierwszej bety; poniżej to,
co trzeba zrobić ręcznie (konta, klucze, prawnik) — tego nie da się zrobić z repozytorium.

## Wersje

- Jedno źródło: `version:` w `app/pubspec.yaml`, format `X.Y.Z+N` (test `release_test.ts` pilnuje formatu).
  Android bierze `versionName`/`versionCode` z Fluttera, iOS `CFBundleShortVersionString`/`CFBundleVersion` też.
- Każda wysyłka do sklepu: **zwiększyć N** (numer builda musi rosnąć w obu sklepach). `X.Y.Z` zmieniać
  przy widocznych zmianach dla testerów.
- Obecna wersja: **0.1.0+1** (pierwsza beta).
- Identyfikatory: Android `com.secondbrain.second_brain`, iOS `com.secondbrain.secondBrain`.
  Do zmiany **przed pierwszą wysyłką** (później się nie da) na docelowy, np. z własną domeną —
  decyzja razem z nazwą aplikacji (otwarte pytanie w 13).

## Przed pierwszą betą (raz)

1. **Prawo** (etap 3): polityka prywatności pod adresem w `PRIVACY_POLICY_URL`, DPA z dostawcą AI
   i z Supabase, przegląd treści zgody na AI, odpowiedzi z `store_privacy.md`.
2. **Backend**: projekt Supabase w UE, `supabase db push`, sekrety funkcji (klucz AI, `FCM_SERVICE_ACCOUNT`),
   deploy wszystkich funkcji, Vault + `supabase/cron.sql`, buckety `photos` i `exports`;
   Realtime → Settings: wyłączyć „Allow public access” (apka używa tylko prywatnego kanału `user:<uid>`).
3. **Firebase / push**: projekt, `google-services.json`, `GoogleService-Info.plist`, klucz APNs,
   `FirebasePushTokenSource` (Blokery w `PROGRESS.md`).
4. **Logowanie**: klient OAuth Google (Android SHA-1 i iOS), Sign in with Apple (wymagane na iOS,
   gdy jest logowanie Google), adresy przekierowań w Supabase Auth.
5. **Usuwanie konta przez WWW** (wymóg Google Play): strona z instrukcją i formularzem/adresem e-mail
   do prośby o usunięcie; link w Play Console. W aplikacji usuwanie już jest (Ustawienia → Usuń konto).
6. **Kategoria wiekowa 18+**: kwestionariusze w obu sklepach + oświadczenie przy rejestracji.
7. **Podpis Androida**: klucz uploadu (`keytool`), `key.properties` poza repozytorium, Play App Signing.
   W repozytorium nie ma żadnych kluczy (zasada z `CLAUDE.md`).

## iOS — TestFlight

1. Apple Developer Program, App ID z capability Push Notifications i Sign in with Apple.
2. App Store Connect: nowa aplikacja, App Privacy (z `store_privacy.md`), dane kontaktowe do review.
3. `flutter build ipa --dart-define-from-file=.env` → upload (Xcode Organizer albo Transporter).
4. Testy wewnętrzne od razu; zewnętrzne (do 10 000 osób) po krótkim Beta App Review — opisać,
   że to asystent AI i gdzie jest zgoda (wytyczna 5.1.2(i)).

## Android — test zamknięty

1. Konto Google Play Console. **Nowe konto osobiste: przed produkcją wymagany test zamknięty
   z co najmniej 12 testerami zapisanymi nieprzerwanie przez 14 dni** — zaplanować to od pierwszego
   dnia bety, licznik zaczyna się dopiero, gdy testerzy dołączą.
2. Data safety (z `store_privacy.md`), deklaracja aplikacji z generatywną AI (zgłaszanie treści:
   „Zgłoś” pod odpowiedzią — jest), link do usuwania konta przez WWW.
3. `flutter build appbundle --dart-define-from-file=.env` → ścieżka „Test zamknięty”, lista testerów
   (Google Group albo e-maile).

## Przed każdą wysyłką

- [ ] `flutter analyze`, `flutter test`, `supabase/tests/run.sh` — zielone.
- [ ] Przebieg `/evals` (≥ 90% w 3 przebiegach) po każdej zmianie promptu lub narzędzi.
- [ ] Zwiększony numer builda w `pubspec.yaml`.
- [ ] Migracje wypchnięte i funkcje wdrożone **przed** wydaniem apki, która ich potrzebuje.
- [ ] Zrzut z `ai_usage_report` z ostatniego tygodnia przejrzany (`costs.md`).
- [ ] Notatka dla testerów: co nowego i co sprawdzić.
