# Lista kontrolna przed mergem `night` → `main`

> Aktualny przegląd z werdyktem: `docs/review_night.md` (2026-12-23). Do merge'u idzie `local-mode`, nie samo `night`.

Stan na 2026-12-07. `main` ma tylko szkielet z 2026-11-23, więc merge wnosi prawie całą aplikację:
121 commitów, 282 pliki, ok. 47 tys. linii (etapy 0–8 z `PROGRESS.md`).

## Co się zmieniło od `main`

| Etap | Zakres |
|---|---|
| 0 | Flutter + Riverpod, 5 motywów i tokeny, kafelki z fizyką miękkiego obrysu, siatka, panel kafelka, „Ogranicz ruch”, dostępność |
| 1 | Supabase: schemat, RLS, wyzwalacze, `reorder_tiles`, lokalna baza drift + outbox i synchronizacja offline-first, logowanie (e-mail, Google, Apple) |
| 2 | Czat z AI (Edge Function `chat`, SSE, narzędzia, potwierdzenia, cofanie), szybkie dodawanie (`quick_add`), zgoda na AI, „Zgłoś” |
| 3 | Przypomnienia lokalne i push (FCM), podsumowania dnia, eksport i usuwanie konta, ukrywanie treści powiadomień |
| 4 | Klocki: wykres low-poly z prognozą, liczba, seria, słupki, suwak, chipsy Lodówki, zdjęcie lodówki, powracające pomysły |
| 5 | Pamięć faktów, limity kosztów AI, materiały do publikacji (`docs/release.md`) |
| 6 | Blokada biometrią, dyktowanie, widget ekranu głównego, kalendarz telefonu w czacie, Realtime Broadcast, ewaluacje `/evals` |
| 7 | Poprawki ze zrzutów z telefonu (paski systemowe, edge-to-edge, odstępy, dane demo) i nowa fizyka „balon z wodą” + ukryty ekran strojenia |
| 8 | Przegląd przed mergem: poprawki błędów (synchronizacja, czat, przeciąganie, powiadomienia), limit ciała żądań, wyzwalacz właściciela, goldeny, test dostępności, mniej przebudów pulpitu |

Testy: `flutter test` 432 (w tym 28 goldenów ekranów i przegląd dostępności), `supabase/tests/run.sh` — 18 testów SQL + 172 testy Edge Functions. `flutter analyze` czysto.

## Ryzyka

1. **Synchronizacja po znaczniku czasu** (`updated_at` / `done_at`): wiersz zatwierdzony później z wcześniejszym znacznikiem może zostać pominięty do następnej zmiany tego wiersza. Rzadkie; pełna naprawa wymagałaby kursora z serwera (np. numeru zmian).
2. **Odrzucone zmiany są usuwane z kolejki** po 5 odmowach serwera (tylko błędy danych/uprawnień, nigdy sieciowe). Lepsze niż zablokowana kolejka, ale taka zmiana przepada po cichu (jest tylko log).
3. **Odznaczenie rutyny** (`routine_logs` bez `deleted_at`) nie przechodzi na inne urządzenia — bloker w `PROGRESS.md`, wymaga zmiany kontraktu.
4. **Fizyka kafelków** odbiega świadomie od 5.2 (limit 13% zamiast 7%, luźniejsze ścianki) — decyzja właściciela. Wydajność 60 Hz sprawdzona tylko testami, nie na urządzeniu.
5. **Goldeny** zależą od renderowania czcionek na Linuksie. Na innym systemie odśwież je: `flutter test --update-goldens test/goldens`.
6. **Nowe migracje** (20 plików, ostatnia `20261207000000_parent_owner.sql`) jeszcze nie były uruchomione na prawdziwym projekcie Supabase.
7. **Wtyczki natywne** (`image_picker`, `local_auth`, `speech_to_text`, `home_widget`, `device_calendar_plus`, `flutter_local_notifications`) nie były budowane na iOS ani na fizycznym Androidzie.
8. **Robocze identyfikatory aplikacji i podpis debug** — przed pierwszą wysyłką do sklepu trzeba je ustalić (nie da się ich później zmienić).

## Do zrobienia ręcznie przed mergem lub tuż po nim

- [ ] Projekt Supabase w UE: URL i klucz publikowalny w `.env`, szablon maila logowania z `{{ .Token }}`, klienci OAuth Google i Apple.
- [ ] `supabase db push` (wszystkie migracje, buckety i polityki Storage), deploy wszystkich Edge Functions, sekrety (klucz modelu, `FCM_SERVICE_ACCOUNT`).
- [ ] Realtime: wyłączyć publiczny dostęp do kanałów.
- [ ] Sprawdzić `cache_share` (udział trafień cache promptu) dla `chat` po pierwszych rozmowach.
- [ ] Vault (`project_url`, `secret_key`) i `supabase/cron.sql` (pg_cron + pg_net).
- [ ] Firebase: `google-services.json`, `GoogleService-Info.plist`, klucz APNs, klasa `FirebasePushTokenSource`.
- [ ] Natywne układy widgetu (`docs/home_widget.md`).
- [ ] Kroki prawne i sklepowe z `docs/release.md` (prawnik, DPA, polityka prywatności, strona WWW usuwania konta, identyfikatory, podpis Androida).
- [ ] Opcjonalnie: 10 zdjęć lodówek do `evals/fridge` i przebieg ewaluacji.

## Co sprawdzić na telefonie

Zebrane z Dziennika. Tryb demo wystarcza do sekcji 1–4; reszta wymaga backendu. Sprawdzić na Androidzie i iOS, w każdym z 5 motywów (jasnych i Ciemnym), przy czcionce 100% i największej.

### 1. Wygląd i układ
- [ ] Paski systemowe: godzina i ikony czytelne w 4 jasnych motywach, białe w Ciemnym; także w czacie i ustawieniach.
- [ ] Edge-to-edge: brak szarego paska na dole pulpitu, panelu kafelka i czatu; ikony nawigacji widoczne (gesty i 3 przyciski).
- [ ] Ostatni kafelek przewija się cały ponad „Rozmowa” (też przy tekście 200%).
- [ ] „Na dziś”: 3 z 5 → wiersze + „+2 więcej”; ucinanie treści w małych kafelkach, wysokość wierszy checklisty.
- [ ] Duże kafelki z samym statusem — czy pusta przestrzeń nie razi (decyzja 7.8 w `docs/decisions.md`).
- [ ] Kółka „Odcień”: szare „Chmurka” odcięte od tła w Ciemnym, obrysy w jasnych motywach nie za ciężkie.
- [ ] Przyciski panelu kafelka i radia w Ustawieniach w jasnych motywach — ciemniejszy akcent (8.7).
- [ ] Płynne przejście kolorów przy zmianie motywu; ekran Ustawień.
- [ ] Klocki: wzgórza wykresu czytelne na każdym motywie, przerywana prognoza nie myli się z pomiarami, podpisy miesięcy; zielone kamyki serii na miętowym kafelku; słupki w małym kafelku; suwak Energii; chipsy Lodówki (dotknięcie usuwa produkt).
- [ ] Panel Siłowni i Energii: wykres i suwak w panelu, suwak nie gryzie się z przewijaniem; wysokość panelu, czytelność paska „Cofnij”.

### 2. Fizyka kafelków i przeciąganie
- [ ] Przytrzymanie 2–3 s: kafelek zostaje wgnieciony; po puszczeniu 1–2 drgnięcia i spokój w < 0,8 s, bez „galarety”.
- [ ] Wgniecenie najgłębsze pod palcem, płynie za palcem przy przesuwaniu, reszta lekko się wydyma; treść tylko delikatnie pływa.
- [ ] Przewinięcie zaczęte na kafelku puszcza go.
- [ ] Przytrzymanie 400 ms podnosi kafelek; sąsiedzi robią miejsce bez przesadnej sprężystości; „wpadanie” na miejsce; kolejność zostaje po ponownym uruchomieniu.
- [ ] Szybkie przeciągnięcie i zatrzymanie: krótkie „chlupnięcie”; wolne przeciąganie bez drżenia. Przeciąganie przy krawędzi ekranu (brak autoprzewijania).
- [ ] Haptyka przy podniesieniu i upuszczeniu — wyczuwalna, nie natrętna.
- [ ] Suwak w kafelku nie gryzie się z gnieceniem i przeciąganiem.
- [ ] Nudge/urgent nie irytują.
- [ ] „Ogranicz ruch” (systemowe i w apce): nic się nie gniecie ani nie skaluje, przeciąganie działa.
- [ ] Ustawienia → „Strojenie fizyki” (demo): suwaki płynne, podgląd reaguje, pulpit używa nowych wartości, „Skopiuj wartości” — jeśli strojenie da lepsze wartości, wpisać je w `SoftBodyParams`.
- [ ] Przeciąganie, gdy w tle przyjdzie zmiana z czatu lub drugiego urządzenia (np. „schowaj kafelek X”) — brak zawieszenia (8.2).

### 3. Wydajność (tryb profile, średni Android)
- [ ] 60 Hz przy dotyku, przeciąganiu i kilku kafelkach naraz (DevTools → Performance); koszt cieni z blur; przejście RRect ↔ miękki obrys niewidoczne.
- [ ] Płynne odhaczanie pozycji i suwak Energii przy wielu kafelkach (8.8).

### 4. Dostępność
- [ ] TalkBack i VoiceOver na pulpicie i w panelu kafelka (etykiety kafelków, „Przesuń wyżej/niżej”).
- [ ] Pulpit, panel, czat i ustawienia przy największej czcionce systemowej.

### 5. Czat, szybkie dodawanie, synchronizacja (z backendem)
- [ ] Pierwszy start nowego konta: powitanie → zgoda (czytelność i długość tekstu) → rozmowa; pytania modelu krótkie i luźne.
- [ ] Wpis „Wrzuć coś…” z klawiatury i w trybie samolotowym — po powrocie sieci trafia na serwer; „Cofnij”.
- [ ] W trakcie odpowiedzi czatu włączyć tryb samolotowy — komunikat i „Spróbuj ponownie” (8.3).
- [ ] „Zgłoś” łatwy do trafienia, ale nie rzuca się w oczy; komunikat przy limicie wiadomości.
- [ ] Zmiana zrobiona przez AI albo na drugim urządzeniu pojawia się na pulpicie bez odświeżania (Realtime).
- [ ] Tekst kafelka Siłownia przy prognozie brzmi naturalnie; treść podsumowań dnia (ton, długość).
- [ ] Pamięć: lista faktów i potwierdzenie usunięcia.
- [ ] Kafelek bez aktywności 14 dni robi się mały na końcu i wraca po nowej rzeczy; pomysł wraca w podsumowaniu po 3 dniach.

### 6. Powiadomienia
- [ ] Przyciski pod przypomnieniem przy zamkniętej apce; odhaczenie dociera na serwer po otwarciu; „Za godzinę” późnym wieczorem.
- [ ] Kilka szybkich zmian pod rząd (np. odhaczenie kilku rutyn) — bez zdublowanych powiadomień (8.4).
- [ ] Push o urodzinach (po skonfigurowaniu Firebase); ukrywanie treści powiadomień na ekranie blokady.

### 7. Funkcje natywne
- [ ] Zdjęcie lodówki z aparatu i galerii (iOS, Android), czas obróbki dużego zdjęcia, miniatura; end-to-end z backendem.
- [ ] Blokada biometrią: odcisk/twarz/PIN, blokada po 5 min w tle; build Androida po zmianie aktywności.
- [ ] Dyktowanie po polsku i prośba o mikrofon.
- [ ] Widget ekranu głównego odświeża się po odhaczeniu w apce.
- [ ] Kalendarz telefonu: prośba o zgodę (iOS 17+ pełny dostęp, Android), plan dnia w czacie z zajęciami, wydarzenia całodniowe i powtarzające się.

### 8. Konto
- [ ] Ostrzeżenie przed usunięciem konta, usunięcie konta, link eksportu danych (otwarcie i kopiowanie).
