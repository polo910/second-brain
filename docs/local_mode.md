# Tryb lokalny

Apka działa naprawdę, ale bez konta, bez serwera i bez AI. Wszystko zapisuje się tylko na telefonie.

Tryb wybiera się przy budowaniu:

| Tryb | Kiedy | Dane |
|---|---|---|
| Supabase | podane `SUPABASE_URL` i klucz (zawsze ma pierwszeństwo) | konto + kopia na telefonie |
| **Lokalny** | bez Supabase, z `--dart-define=LOCAL_MODE=true` | tylko telefon |
| Demo | bez Supabase i bez tej flagi | przykładowe, nic się nie zapisuje |

## Co działa

- **„Wrzuć coś…”** zapisuje od razu do Skrzynki. Przycisk „Skrzynka: N” pod polem otwiera listę; dotknięcie wpisu pozwala zrobić z niego zadanie, przypomnienie, zakup, pomysł, wydarzenie, rutynę albo produkt w lodówce i wybrać kafelek. Długa notatka zachowuje pełną treść: w zadaniu, zakupie i pomyśle widać ją po przytrzymaniu → „Edytuj”, a przy wydarzeniu, rutynie i produkcie notatka zostaje też w Skrzynce.
- **Kafelki:** „Dodaj kafelek” pod siatką (zadania, zakupy, lodówka, rutyny, urodziny i wydarzenia, pomiar z wykresem, suwak 1–10, pomysły). W widoku kafelka: nazwa, odcień, rozmiar, kolejność, „Schowaj”, „Usuń”. Schowane wracają przez „Schowane: N” pod siatką.
- **Pozycje:** „Dodaj” w widoku kafelka. Przytrzymanie pozycji: „Edytuj”, przeniesienie, termin, usunięcie. Odhaczanie i „Cofnij” jak zwykle.
- **Rutyny i serie:** codziennie, w wybrane dni, co kilka dni, kilka razy w tygodniu (te ostatnie bez powiadomień, widać postęp).
- **Przypomnienia** z przyciskami „Zrobione”, „Za godzinę”, „Jutro”, cisza nocna i najwyżej 4 powiadomienia dziennie (rzeczy z tej samej minuty łączą się w jedno; nadwyżka jest tylko na „Na dziś”, także gdy podasz dokładną godzinę). Godzina podana wprost nie podlega ciszy nocnej. Wydarzenia przypominają 7 dni przed, dzień przed i w dniu, godzinę po porze pobudki — także te z godziną, więc na wizytę o 8:00 dodaj osobne przypomnienie. Powiadomienia rutyn i wydarzeń są zaplanowane na 14 dni do przodu (razem najwyżej 48): otwórz apkę co najmniej raz na dwa tygodnie.
- **Ustawienia:** motyw, blokada biometrią (zasłania całą apkę przy starcie i po 5 minutach poza nią), godziny dnia i cisza nocna, ukrywanie treści powiadomień, fakty o sobie, zapis wszystkich danych do pliku JSON, usunięcie wszystkich danych.
- **Kalendarz telefonu** (po włączeniu w Ustawieniach): dzisiejsze wydarzenia w widoku kafelka „Na dziś”.

## Czego nie ma bez AI

Rozmowy, rozpoznawania zdjęć lodówki, automatycznego sortowania Skrzynki, tekstów i podpowiedzi na kafelkach, wieczornego podsumowania i powracających pomysłów. Czat mówi o tym wprost i pozwala zapisać wpisany tekst do Skrzynki.

Dyktowanie używa rozpoznawania mowy telefonu. Sama apka nic nie wysyła, ale usługa mowy w telefonie może korzystać z internetu.

## Ważne: gdzie są dane

- Dane są **tylko w tej apce na tym telefonie**. **Odinstalowanie apki je usuwa.** Co jakiś czas zapisz kopię: Ustawienia → „Pobierz moje dane”. Wczytania pliku z powrotem jeszcze nie ma; to kopia do wglądu i na wypadek awarii.
- Kolejne wersje wgrywaj **na wierzch** (`adb install -r`, niżej), zawsze z tego samego miejsca (GitHub albo ten sam komputer). Wersja podpisana innym kluczem nie zainstaluje się bez odinstalowania starej.
- `flutter run` i `flutter install` przy niezgodnym podpisie mogą same odinstalować starą wersję, dlatego niżej jest `adb`.
- Android może robić własną kopię danych apki na koncie Google (systemowa „Kopia zapasowa”).

## Budowanie na GitHubie (bez Fluttera na komputerze)

Każda zmiana w `app/` na gałęzi `local-mode` sama buduje APK (`.github/workflows/apk.yml`). Gotowy plik `second-brain.apk` jest w wydaniu [apk-local-mode](https://github.com/polo910/second-brain/releases/tag/apk-local-mode): otwórz je na telefonie w przeglądarce, zalogowany na GitHubie, pobierz i zainstaluj.

- Pierwszy raz odinstaluj wersję demo z komputera (inny podpis). Kolejne wersje z GitHuba wchodzą na wierzch, dane zostają.
- Podpis to stały klucz `.github/debug.keystore`. Nie zmieniaj go: z innym kluczem trzeba by odinstalować apkę i stracić dane. Klucz jest tylko do prywatnych wersji, do sklepu potrzebny będzie osobny, poza repo.
- Żeby wersje z komputera też wchodziły na wierzch, skopiuj ten klucz raz: `Copy-Item .github\debug.keystore "$env:USERPROFILE\.android\debug.keystore"` (z katalogu repo; zastępuje klucz debug komputera).

## Budowanie i wgranie (Windows, PowerShell)

Raz, pobranie gałęzi:

```powershell
cd D:\dev\second-brain
git fetch origin
git switch local-mode
git pull
```

Jeśli `git switch` powie, że masz niezapisane zmiany, najpierw `git stash`. Później, gdy gałąź się zmieni: `git pull`.

Jeśli `git switch` powie `invalid reference`, wpisz `git switch -c local-mode origin/local-mode`.

Budowanie (kilka minut za pierwszym razem; jeśli coś nie gra, `flutter doctor` pokaże, czego brakuje):

```powershell
cd D:\dev\second-brain\app
flutter pub get
flutter build apk --release --dart-define=LOCAL_MODE=true
```

Wgranie (telefon podłączony kablem, włączone debugowanie USB):

```powershell
& "$env:LOCALAPPDATA\Android\Sdk\platform-tools\adb.exe" devices
& "$env:LOCALAPPDATA\Android\Sdk\platform-tools\adb.exe" install -r build\app\outputs\flutter-apk\app-release.apk
```

Pierwsze polecenie ma pokazać telefon z dopiskiem `device`. Gdy pokaże `unauthorized`, zaakceptuj okno na telefonie.

Jeśli zobaczysz `INSTALL_FAILED_UPDATE_INCOMPATIBLE`, na telefonie jest wersja z innym podpisem. Dopóki była to tylko wersja demo, możesz ją odinstalować bez straty. Jeśli masz już dane w trybie lokalnym, najpierw zapisz je do pliku.

## Pierwsze kroki na telefonie

1. Otwórz apkę: imię i motyw → „Dalej”.
2. Wpisz coś w „Wrzuć coś…”, otwórz „Skrzynka: 1”, dotknij wpisu, wybierz „Przypomnienie”, dzień i godzinę za kilka minut, „Zapisz”.
3. Zgódź się na powiadomienia, wyjdź z apki, poczekaj i dotknij „Zrobione” w powiadomieniu. Po powrocie rzecz ma być odhaczona. Powiadomienie może przyjść kilka minut później; dokładną godzinę włącza Ustawienia → „Dokładne godziny przypomnień”.
4. Zamknij apkę całkiem i otwórz ponownie: wszystko ma zostać.
5. Ustawienia → „Pobierz moje dane” → wybierz miejsce → otwórz plik.

## Przejście na Supabase

1. Przygotuj projekt według `docs/merge_checklist.md` (migracje, funkcje, `.env`). Najpierw przeczytaj `docs/review_night.md`.
2. Zapisz kopię danych do pliku (Ustawienia → „Pobierz moje dane”).
3. Na tym samym komputerze zbuduj wersję z Supabase i wgraj ją **na wierzch**, bez odinstalowania:

   ```powershell
   cd D:\dev\second-brain\app
   flutter build apk --release --dart-define-from-file=../.env
   & "$env:LOCALAPPDATA\Android\Sdk\platform-tools\adb.exe" install -r build\app\outputs\flutter-apk\app-release.apk
   ```

4. Zaloguj się. Apka zapyta: „Przenieść dane z tego telefonu na konto?”.
   - **Przenieś** — dane trafiają na konto. Gdy połączenie się urwie, reszta wyśle się sama później. Kopia z telefonu znika dopiero, gdy serwer przyjmie wszystko. Jeśli w międzyczasie dodasz coś w wersji bez konta, kopia zostaje, a apka zapyta jeszcze raz; drugie przeniesienie nie robi dubli.
   - **Nie teraz** — nic się nie zmienia; później: Ustawienia → „Przenieś dane z trybu bez konta”.

Co dzieje się przy przenoszeniu: „Na dziś” i „Bare minimum” łączą się z kafelkami konta (z ich nazwą, odcieniem i rozmiarem), inne kafelki dochodzą na końcu. Rzeczy usunięte wcześniej nie są przenoszone. Fakty o sobie trafiają na serwer i, po zgodzie na AI, zobaczy je asystent. Wpisy ze Skrzynki posortuje nocne zadanie serwera (też dopiero po zgodzie). Przypomnienia o wydarzeniach przejmuje serwer: planuje je w nocy i wysyła przez Firebase, więc bez Firebase nie przyjdą.

## Jak to jest zrobione

- `lib/data/app_config.dart` — `AppConfig.mode`, jedyne miejsce wyboru trybu.
- `lib/data/on_device_db.dart` — `OnDeviceDb`: te same tabele co zwykle, osobny plik `second_brain_local.sqlite`, bez kolejki do wysłania; liczy `next_due_on`.
- `lib/features/local_mode/` — ręczne zapisy, formularze, skrzynka, ustawienia.
- `lib/data/local_import.dart` — przeniesienie na konto.
