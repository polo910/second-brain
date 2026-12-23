# Przegląd gałęzi `night` przed mergem

Data: 2026-12-23. Przeglądany stan: `origin/night` (`f40a3b1`). Poprawki są na `local-mode`, która zawiera całe `night`.

Zakres: poważne błędy, utrata danych, bezpieczeństwo, martwy kod. Backend przejrzał osobny agent bez wiedzy o wcześniejszych etapach, a poprawiane rzeczy sprawdziłem potem w kodzie. „Uruchomione” = błąd odtworzony na tymczasowym Postgresie 16 ze wszystkimi migracjami i prawdziwym kodem funkcji. „Z kodu” = prześledzone, nieuruchomione.

## Werdykt

**`night` w stanie `f40a3b1` nie nadaje się do merge'u do `main`.** Miała trzy błędy krytyczne, w tym cichą utratę zmian użytkownika, i żadnego nie wykrywały testy.

**`local-mode` (= `night` + poprawki) nadaje się do merge'u do `main`** pod warunkami:

1. Mergujesz `local-mode`, nie samo `night`.
2. Przed pierwszym prawdziwym kontem poprawione są punkty 4, 5 i 6 niżej (limity AI, potwierdzanie usuwania, podwójne wpisy). Nie blokują merge'u, bo dziś żaden serwer nie działa.
3. Przed włączeniem Firebase poprawione są punkty 7 i 8.
4. Migracje i funkcje przechodzą próbę na prawdziwym, pustym projekcie Supabase. Tu nie było do tego dostępu.

Do używania w trybie lokalnym żaden z tych warunków nie jest potrzebny.

## Krytyczne — naprawione na `local-mode`

### K1. Druga z dwóch zmian zrobionych offline znikała po cichu
- **Gdzie:** `supabase/migrations/20261209000000_newer_wins.sql:10`
- **Scenariusz:** offline odhaczasz zadanie, minutę później zmieniasz mu nazwę. Po połączeniu pierwsza zmiana dostaje czas serwera, więc druga wygląda na starszą i jest pomijana bez błędu. To samo ze zmianą nazwy kafelka po dodaniu do niego rzeczy.
- **Sprawdzenie:** uruchomione; nowy test nie przechodził na starej wersji.
- **Poprawka:** osobna kolumna `edited_at` (`20261223000000_edit_time.sql`), testy w `triggers_test.sql`.

### K2. Zerwane połączenie w czacie powodowało podwójne zapisy
- **Gdzie:** `supabase/functions/chat/index.ts:22-33`, `chat/chat.ts:352-363`
- **Scenariusz:** prosisz asystenta o dodanie rzeczy i tracisz zasięg. Narzędzie już zapisało, ale odpowiedź nie, więc „Spróbuj ponownie” zapisywało drugi raz.
- **Sprawdzenie:** uruchomione (Deno, rozłączony klient, 2 takie same zadania).
- **Poprawka:** `eventStream` w `chat.ts` kończy pracę mimo rozłączenia, testy w `chat_test.ts`. Czy prawdziwy Edge Runtime nie ubija funkcji po rozłączeniu, trzeba sprawdzić na Supabase.

### K3. Wieczorne podsumowania kończyły się na zawsze po krótkiej awarii
- **Gdzie:** `supabase/functions/daily_digest/digest.ts:117, 136`, `supabase/migrations/20261130000600_plan_digest.sql:24`
- **Scenariusz:** model nie odpowiada przez 3 minuty o 21:00 → żadnego podsumowania już nigdy. Przy godzinie między 00:00 a 04:00: trzy takie same powiadomienia, potem cisza.
- **Sprawdzenie:** uruchomione.
- **Poprawka:** po trzeciej próbie planowany jest następny wieczór; `20261223000100_digest_retry.sql`; testy w `daily_digest_test.ts`.

## Warto — pewne, naprawione przy okazji

- **N1. Przeniesiona pozycja znikała z ekranu.** `app/lib/features/dashboard/block_values.dart` (`moveTargets`, `move`): zadanie przeniesione do „Zakupów” nie było widoczne na żadnym kafelku. Teraz widać tylko pasujące kafelki, a rodzaj zmienia się razem z listą. Test: `move_entry_test.dart`.
- **N2. Wylogowanie kasowało niewysłane zmiany bez pytania.** `app/lib/features/settings/settings_screen.dart` (`clearAll` przed `signOut`). Teraz najpierw wysyła, a gdy się nie da, pyta. Test: `sign_out_test.dart`.
- **N3. Nocne porządki zatrzymywały się na jednym błędnym koncie albo przy ok. 1000 przypomnień**, a wtedy nie kasowały też zdjęć po 30 dniach. `supabase/functions/maintenance/maintenance.ts:80-121`. Uruchomione. Test: `maintenance_test.ts`.
- **N4. „Zrobione” w powiadomieniu przy apce w tle nie było widoczne po powrocie** (zapis z drugiego połączenia z bazą), a dwa zapisy naraz mogły dać błąd „database is locked”. `app/lib/data/local_db.dart`. Test: `local_reminders_test.dart` (samej blokady nie odtwarzałem).
- **N5. Uprawnienie do internetu w wydaniu release** pochodziło tylko z wtyczki logowania Google. Teraz jest w głównym `AndroidManifest.xml`.

## Warto — opisane, nienaprawione

1. **Eksport konta ucina dane do 1000 wierszy na tabelę.** `supabase/functions/account/account.ts:41`. Ponad 1000 wiadomości czatu: reszty nie ma w pliku i nic o tym nie mówi. Uruchomione z udawanym limitem PostgREST. Propozycja: pobierać stronami w stałej kolejności.
2. **Drugie urządzenie może nie zobaczyć wierszy dodanych offline.** Nowy wiersz zachowuje czas z telefonu, a urządzenia pobierają od ostatniego znanego czasu. Wiersz z 10:00 wysłany o 12:00 omija urządzenie, które pobierało o 11:00. Wstawianie sprawdzone uruchomieniem, pobieranie z kodu. Propozycja: osobna kolumna z czasem serwera jako kursor. Przy jednym telefonie bez znaczenia. (Przenoszenie danych lokalnych ustawia czas przeniesienia, więc dotyczy go to tylko przy długiej przerwie w wysyłaniu.)
3. **Nocne porządki czytają najwyżej 1000 wydarzeń każdego rodzaju** ze wszystkich kont. `maintenance.ts` (`planEventReminders`). Z kodu. Propozycja: strony po id.
4. **Limity AI można wyzerować.** `supabase/functions/chat/chat.ts` (`checkRateLimits`), podobnie w `quick_add.ts`. Liczą wiersze `messages`, które użytkownik może usunąć, choćby przyciskiem „Usuń historię chatu”. Uruchomione. Skutek: koszt po stronie właściciela. Propozycja: liczyć z `ai_usage`.
5. **Potwierdzenie usuwania wielu rzeczy da się obejść.** `supabase/functions/_shared/tools.ts:1631-1635, 1416`. Próg 5 liczy się na jedno wywołanie, a wywołań może być 12 na wiadomość; `forget_fact` usuwa trwale i bez pytania. Uruchomione: 55 rzeczy bez pytania. Mógłby to wywołać tekst na zdjęciu. Propozycja: liczyć usunięcia w całej wiadomości, a `forget_fact` potwierdzać.
6. **`quick_add` potrafi zapisać wpis dwa razy.** `supabase/functions/quick_add/quick_add.ts:102, 120, 209`. Dwa jednoczesne żądania z tym samym id; albo ponad 3 wywołania narzędzi, gdy zapisuje 3 rzeczy i jeszcze cały tekst do Skrzynki, a noc sortuje go ponownie. Uruchomione. Propozycja: blokada „w toku” jak w czacie i oznaczanie wpisów zapisanych częściowo.
7. **Usunięte wydarzenie i tak przypomni.** `supabase/migrations/20261130000400_claim_reminders.sql:15` nie sprawdza `events.deleted_at`. Uruchomione. Ujawni się po podłączeniu Firebase.
8. **Token powiadomień zostaje przy poprzednim koncie.** `supabase/migrations/20261124000100_rls.sql:11`. Na wspólnym telefonie druga osoba nie dostaje powiadomień, a przychodzą treści pierwszej. Odrzucenie zapisu uruchomione, reszta z kodu. Ujawni się po podłączeniu Firebase. Propozycja: funkcja przejmująca token i usuwanie go przy wylogowaniu.

## Drobiazgi (z kodu)

- `supabase/functions/account/index.ts:28` — błąd listowania plików liczy się jako „brak plików”; konto znika, a pliki zostają do nocnych porządków.
- `supabase/functions/refresh_tiles/refresh.ts:384` — zeruje `refresh_after` także wtedy, gdy nowe odświeżenie zamówiono w trakcie pracy.
- `supabase/config.toml:245` — ustawienia hasła dobre lokalnie; nie wysyłać ich przez `supabase config push` (otworzyłyby rejestrację hasłem bez potwierdzenia e-maila).
- Martwy kod: rozszerzenie `moddatetime` nieużywane po `newer_wins`; stałe kubełków powtórzone w `account.ts:34`; `ScriptedProvider` i `MemoryFiles` służą tylko testom, a jadą z funkcjami; `kick` (`soft_body.dart`), `systemBarIconColor` (`app_theme.dart`) i `isShown` (`fit_column.dart`) nie są używane w apce poza testami; osierocony komentarz na końcu `app/lib/notifications/actions.dart`. `openFromPush` czeka na Firebase, to nie martwy kod.

## Sprawdzone, bez zastrzeżeń

- RLS włączone na każdej tabeli; `ai_usage` i `reminders` tylko do odczytu; własny katalog zdjęć i własny kanał Realtime.
- Wszystkie funkcje `security definer` mają `search_path`; funkcji serwisowych nie wywoła ani anonim, ani zalogowany.
- `verify_jwt` wyłączone tylko dla 4 funkcji harmonogramu, każda sprawdza klucz sekretny. Pozostałe sprawdzają użytkownika.
- Tokeny potwierdzeń: tylko własne, 24 h, jednorazowe.
- Sekrety: w całej historii `night` tylko atrapy testowe.
- Przeniesienie danych lokalnych: wiersze z kolejki wstawione dwa razy na Postgresie z migracjami i RLS, bez błędów i dubli.

## Niesprawdzone

- Prawdziwe Supabase (logowanie, PostgREST, Storage, Realtime, pg_cron, Edge Runtime), prawdziwy model, Firebase.
- Budowanie APK i działanie na telefonie: brak Android SDK w tym środowisku.
- iOS.
