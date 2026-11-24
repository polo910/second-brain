# Postęp

Bieżący etap: **1 — Backend i dane** (specyfikacja, sekcja 13)

## Etap 0 — Szkielet i wygląd

- [x] 0.1 Projekt Flutter (`app/`), Riverpod, struktura katalogów, `flutter analyze` bez ostrzeżeń, pusty test przechodzi. Spec: 8.1, 8.4
- [x] 0.2 Tokeny i 5 motywów w `lib/theme/tokens.dart` + test kontrastu wszystkich par tekst × tło (próg 4,5:1). Spec: 6
- [x] 0.3 Przełączanie motywu z płynnym przejściem (~400 ms) + opcja „według systemu”. Test widgetu. Spec: 6
- [x] 0.4 Model kafelka i klocków w Dart (`Tile`, `Block`, `Source`) zgodny z kontraktem + testy parsowania JSON z przykładu. Spec: 4.1, 4.2
- [x] 0.5 Siatka pulpitu: 2 kolumny, wymiary small/medium/large, kolejność top → position → sleeping → bottom, pakowanie small w pary. Testy układu. Spec: 4.5
- [x] 0.6 Kafelek statyczny (RRect, cień tintShadow, gradient, typografia Nunito, ikony Phosphor) + powitanie i pole „Wrzuć coś…” + przycisk „Rozmowa”. Golden test. Spec: 4.5, 5.1
- [x] 0.7 Klocki `status`, `next_up`, `progress` (bar/drop), `checklist`, `chips`, `countdown` na sztywnych danych testowych. Testy widgetów. Spec: 4.1, 7
- [x] 0.8 Symulacja soft body jako czysta logika (`soft_body.dart`): 32 punkty, sprężyny, stały krok 1/120 s, próg wyłączenia. Testy: powrót do spoczynku, liczba przebić, brak eksplozji przy dużym dt. Spec: 5.2
- [x] 0.9 Rysowanie obrysu z punktów (Catmull–Rom → Bezier) w CustomPainter + RepaintBoundary; symulacja tylko dla dotykanego kafelka i sąsiadów. Spec: 5.2
- [x] 0.10 Zachowania: press, drag, release, zderzenie z sąsiadem, pojawienie się, attention nudge/urgent. Spec: 5.2, 5.3
- [x] 0.11 Przeciąganie i zmiana kolejności (długie przytrzymanie), lokalnie, `user_positioned`. Spec: 4.5
- [x] 0.12 Widok kafelka (panel od dołu): lista, menu pozycji, „Przesuń wyżej/niżej”, zmiana tytułu/odcienia/rozmiaru. Spec: 4.6
- [x] 0.13 „Ogranicz ruch” (systemowe + w ustawieniach): bez fizyki, tylko przejścia przezroczystości. Spec: 5.3
- [x] 0.14 Dostępność: etykiety Semantics kafelków i klocków, pola dotyku 48 pt, skalowanie tekstu do 200%. Testy semantyki. Spec: 5.4
- [x] 0.15 Podsumowanie etapu w dzienniku: lista rzeczy do obejrzenia na telefonie (płynność 60 fps w trybie profile, wygląd motywów, „feel” sprężyny).

## Etap 1 — Backend i dane

- [x] 1.1 `supabase/` (CLI, config, lokalne uruchomienie), migracja schematu z 9.2, wszystkie tabele i rozszerzenia. Spec: 9
- [x] 1.2 RLS i polityki dla każdej tabeli (`to authenticated`, `(select auth.uid())`), wyjątki dla `ai_usage` i `reminders`, indeksy. Spec: 9.2
- [x] 1.3 Wyzwalacz nowego użytkownika (profil + kafelki „Na dziś” i „Bare minimum”), triggery `updated_at`. Spec: 9.2
- [ ] 1.4 Test RLS na dwóch kontach: każde próbuje czytać i pisać dane drugiego przez każdą tabelę. Spec: 12
- [ ] 1.5 Logowanie w apce: e-mail, Google, Apple; klucz publikowalny z `.env`. Spec: 8.1
- [ ] 1.6 Lokalna baza Drift: kopia tabel danych, pulpit rysowany z lokalnej bazy. Spec: 8.6
- [ ] 1.7 Synchronizacja: pobieranie zmian po `updated_at`, `outbox` z upsertami po `id`, miękkie usuwanie. Test zapisu offline. Spec: 8.6
- [ ] 1.8 Realtime (Postgres Changes z filtrem `user_id`) → odświeżanie lokalnej bazy. Spec: 8.1
- [ ] 1.9 RPC `reorder_tiles(ids[])` i podłączenie przeciągania do bazy. Spec: 4.5
- [ ] 1.10 Klocki liczone z prawdziwych źródeł (`today`, `items`, `routines`, `events`) + definicja doby z `day_rollover`. Spec: 4.2

## Etapy 2–3

Rozbij na zadania po skończeniu etapu 1 (zasady w `CLAUDE.md`). Spec: 10, 11, 12, 13.

## Blokery

(brak)

## Dziennik

- 2026-11-23 · 0.1 gotowe: projekt Flutter w `app/` (iOS, Android), Riverpod, katalogi `lib` z 8.4, test startu aplikacji; `flutter analyze` i `flutter test` czyste. Nic do oglądania na telefonie, nie uruchamiano na urządzeniu.
- 2026-11-24 · 0.2 gotowe: `lib/theme/tokens.dart` (5 motywów × wszystkie tokeny, `contrastRatio` wg WCAG) + test kontrastu text/textMuted × bg/surface/6 odcieni oraz onAccent × accent; wszystkie ≥ 4,5:1. Na telefonie nic jeszcze do oglądania (tokeny nie są podpięte do UI).
- 2026-11-24 · 0.3 gotowe: `themeChoiceProvider` (motyw stały albo „według systemu” Pudrowy ↔ Ciemny), tokeny w `ThemeData` jako `AppColors` z interpolacją, przejście 400 ms easeInOut przez `MaterialApp`; testy widgetu (domyślny, przejście w połowie i po końcu, tryb systemowy). Na telefonie: płynność przejścia kolorów, gdy pojawi się ekran ustawień.
- 2026-11-24 · 0.4 gotowe: `lib/tiles/tile.dart` (`Tile`, `Block`, `Source`, `NextUp`, enumy) z ręcznym fromJson/toJson; testy: przykład z 4.2, round-trip, wszystkie źródła, domyślne wartości, błędne dane, ważność tekstów AI. Nic do oglądania na telefonie.
- 2026-11-24 · 0.5 gotowe: `features/dashboard/grid_layout.dart` — `orderTiles` (top → position → uśpione → bottom, bez archiwalnych) i `layoutGrid` (2 kolumny, h = 0,9 × kolumna, pary small, samotny small na 2 kolumny, uśpione jako small); 10 testów układu. Wzrost kafelka przy dużej czcionce zostaje na 0.14. Nic do oglądania na telefonie.
- 2026-11-24 · 0.6 gotowe: `TileCard` (promień 28/22, gradient tint +4%, cień tintShadow 14%/10%, w Ciemnym poświata, kropka attention), Nunito i Phosphor Bold w `assets/fonts`, `icons.dart` (70 ikon, fallback `sparkle`), pulpit z powitaniem wg pory dnia, polem „Wrzuć coś…” i przyciskiem „Rozmowa”, i18n w `lib/l10n` (pl); kafelki na razie z `sample_tiles.dart`; model przeniesiony do `lib/data/tile.dart` (8.4). Goldeny: kafelki Pudrowy/Ciemny + pulpit (generowane na Linuksie; flutter_test rysuje cienie jako twarde krawędzie). Na telefonie obejrzeć: miękkość cieni i gradientu, poświatę w Ciemnym, czytelność Nunito, wygląd przycisku „Rozmowa”.
- 2026-11-24 · 0.7 gotowe: `tiles/blocks.dart` (status, next_up, progress bar z falką low-poly i kropla z fasetek, checklist z polami 48 pt i stanem dla czytnika, chips, countdown z odmianą „dzień/dni”, „+N więcej” wg max_visible), `LowPolyPalette`, `BlockData`; pulpit na przykładowych danych, odhaczanie zmienia „3 z 5”. Na telefonie: wygląd paska i kropli (kropla mała — może trzeba ją powiększyć), wysokość wierszy checklisty w kafelku, ucinanie treści w małych kafelkach.
- 2026-11-24 · 0.8 gotowe: `tiles/soft_body.dart` — 32 punkty równo po obwodzie zaokrąglonego prostokąta z normalnymi, sprężyna do celu (k 320, ζ 0,45) + sąsiedzi 0,35 k, semi-implicit Euler 1/120 s, max 4 kroki na klatkę, limit 7% krótszego boku, próg uśpienia 0,2 px / 0,5 px/s; `press`/`release`/`kick`. Testy: powrót do spoczynku < 0,8 s, przebicia ~20% i ~4% (2 widoczne), limit deformacji, brak eksplozji przy dt = 1 s. Nic do oglądania (bez rysowania).
- 2026-11-24 · 0.9 gotowe: `SoftTilePainter` (obrys Catmull–Rom → Bezier, gradient, cienie tintShadow / poświata rysowane przez painter) w osobnym `RepaintBoundary`, `SoftBodySimulator` (jeden Ticker, ciała tylko dla aktywowanych kafelków, po uspokojeniu powrót do RRect i stop), `neighborsOf` w siatce; pulpit aktywuje dotknięty kafelek + sąsiadów (gesty w 0.10). Testy: krzywa przez punkty, zgodność z RRect w spoczynku, ticker staje, tylko sąsiedzi symulowani. Na telefonie: czy przejście RRect ↔ miękki obrys jest niewidoczne, koszt rysowania cieni z blur w trybie profile.
- 2026-11-24 · 0.10 gotowe: `SoftTile` (wgniecenie od razu na dotyk przez `Listener`, skala 0,97, haptyka light przy prawdziwym tapnięciu, pojawienie się 0 → 1,04 → 1 z drganiem obrysu, nudge 1,00 ↔ 1,015 co 2,5 s, urgent: fala obrysu ±2% co 3 s + mocniejszy tint), w `SoftBody` `drag` (od przyspieszenia), `bump` (zderzenie), `waveOffsets`; pulpit: `press`/`release`/`bumpBetween`. Sprężynowe „wpadanie” pozycji i zderzenia przy przeciąganiu podłączy 0.11; znikanie kafelka dopiero z archiwizacją. Na telefonie: „feel” wgniecenia i 1–2 drgnięć po puszczeniu, czy nudge/urgent nie irytują, czy haptyka nie jest za mocna.
- 2026-11-24 · 0.11 gotowe: przeciąganie po przytrzymaniu 400 ms (`LongPressGestureRecognizer`), na żywo przestawiana kolejność, sąsiedzi odjeżdżają `AnimatedPositioned` z easeOutBack, przy wejściu na sąsiada `bumpBetween`, obrys reaguje na przyspieszenie; po upuszczeniu `reorder.dart` (`applyReorder` jak RPC: przenumerowanie `position`, `user_positioned = true` dla przesuniętego) w `DashboardTiles` (pamięć; RPC w 1.9). Przypięte i uśpione się nie przeciągają. Brak autoprzewijania przy krawędzi ekranu. Na telefonie: czy 400 ms jest wygodne, płynność przeciągania, „wpadanie” na miejsce, czy wgniecenie przy zderzeniu jest widoczne.
- 2026-11-24 · 0.12 gotowe: `features/tile_detail/tile_detail_sheet.dart` — panel od dołu po dotknięciu kafelka: wszystkie pozycje (ukończone zwinięte w „Ukończone (n)”), dotknięcie odhacza, przesunięcie w lewo usuwa z paskiem „Cofnij” na 6 s, przytrzymanie: zmień nazwę / przenieś do innego kafelka / usuń; nagłówek: zmiana tytułu, odcienia (kółka 48 pt z etykietami), rozmiaru, „Przesuń wyżej/niżej”, „Schowaj kafelek” z „Cofnij” na pulpicie. Wszystko lokalnie na danych przykładowych. Bez „zmień termin” (pozycje nie mają jeszcze terminów), bez „Powiedz AI” (chat w etapie 2) i bez wykresu (klocek chart później). Na telefonie: wysokość panelu, wygoda gestów (przesunięcie vs przewijanie), czytelność paska Cofnij.
- 2026-11-24 · 0.13 gotowe: „Ogranicz ruch” = systemowe `disableAnimations` albo przełącznik w nowym ekranie Ustawienia (zębatka obok powitania; tam też wybór motywu z „Według systemu”). Przy włączonym: brak fizyki obrysu, skali, pulsowania i oddychania, kafelek pojawia się przez 200 ms fade, przestawianie bez animacji; kropka attention zostaje. Ustawienia na razie tylko w pamięci. Na telefonie: włączyć systemowe „ogranicz ruch” i sprawdzić, że nic się nie gniecie; obejrzeć ekran Ustawień i przełączanie motywów.
- 2026-11-24 · 0.14 gotowe: etykieta kafelka dla czytnika (`tile_semantics.dart`: tytuł, „Do sprawdzenia”, status, liczby, następne, odliczanie), wiersze checklisty i chipy jako osobne kontrolki z zaznaczeniem, `FitColumn` pokazuje tylko bloki/wiersze mieszczące się w całości (bez uciętych wierszy), przy większej czcionce kafelki rosną w pionie (skala tekstu 1–2 × wysokość), tytuł do 2 linii; testy: etykiety, wytyczne Fluttera dla pól dotyku 48 pt i etykiet, 200% bez przepełnień, kontrast tekstu na chipach i „Następne”. Na telefonie: VoiceOver/TalkBack na pulpicie i w panelu kafelka, systemowa czcionka 200%.
- 2026-11-24 · 0.15 Etap 0 zamknięty. Do obejrzenia na telefonie (`flutter run --profile` na fizycznym urządzeniu, nie debug): (1) płynność 60 fps przy dotyku, przeciąganiu i kilku kafelkach naraz (DevTools → Performance), zwłaszcza koszt cieni z blur; (2) „feel” sprężyny: wgniecenie 3–4%, 1–2 drgnięcia po puszczeniu, brak galarety — parametry w `SoftBodyParams` (k 320, ζ 0,45) i siła przeciągania 0,004; (3) 5 motywów i przejście 400 ms (Ustawienia → Motyw), poświata w Ciemnym, „Według systemu”; (4) nudge i urgent — czy nie męczą; (5) przytrzymanie 400 ms i „wpadanie” na miejsce (easeOutBack); (6) panel kafelka: gesty, pasek Cofnij; (7) czcionka systemowa 200% i VoiceOver/TalkBack; (8) „ogranicz ruch”. Goldeny generowane na Linuksie — na macOS mogą się minimalnie różnić (wtedy `flutter test --update-goldens`).
- 2026-11-24 · 1.1 gotowe: `supabase/` z `supabase init` (CLI 3.3.0 przez npx), migracja `20261124000000_schema.sql` (rozszerzenia + 14 tabel dosłownie z 9.2), testy bazy `supabase/tests/run.sh` (świeży Postgres 16 + shim Supabase + migracje + `*_test.sql`) i `schema_test.sql` (tabele, rozszerzenia, kaskady do auth.users, checki, unikalność logów rutyn). `supabase start` nie działa tu (brak Dockera) — do sprawdzenia lokalnie: `npx supabase@3.3.0 start` i `npx supabase db reset`.
- 2026-11-24 · 1.2 gotowe: migracja `20261124000100_rls.sql` — RLS na wszystkich 14 tabelach, polityka `own_rows` `to authenticated` z `(select auth.uid())` (profiles po `id`), `ai_usage` i `reminders` tylko SELECT, indeksy z 9.2 + `(user_id)` tam, gdzie żaden klucz nie zaczyna się od user_id, GIN trigram na `items.title`; `rls_policies_test.sql` sprawdza to wszystko i że anon nic nie widzi. Nic do oglądania na telefonie.
- 2026-11-24 · 1.3 gotowe: migracja `20261124000200_triggers.sql` — `set_updated_at` (moddatetime) na wszystkich 10 tabelach z `updated_at`, `handle_new_user` dosłownie z 9.2 (profil + „Na dziś” przypięte u góry i „Bare minimum” na dole); `triggers_test.sql` sprawdza profil z domyślnymi wartościami, oba kafelki z klockami i odświeżanie `updated_at` w każdej tabeli. Nic do oglądania na telefonie.
