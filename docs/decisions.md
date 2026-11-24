# Decyzje

(data · decyzja · powód)

- 2026-11-23 · Identyfikator aplikacji oparty na org `com.secondbrain`, nazwa pakietu `second_brain` · spec go nie podaje; przed publikacją w sklepach trzeba potwierdzić docelowy identyfikator.
- 2026-11-23 · Katalogi `supabase/` i `evals/` powstaną w zadaniach, które ich używają (1.1, etap 2) · zadanie 0.1 obejmuje tylko projekt Flutter.
- 2026-11-24 · Wybór motywu na razie tylko w pamięci (Riverpod), bez zapisu · zapis dojdzie z ustawieniami/profilem w etapie 1; brak ekranu wyboru do czasu ustawień.
- 2026-11-24 · Animację motywu robi `MaterialApp` (themeAnimationDuration 400 ms), tokeny jako `ThemeExtension` · najprostsza droga, bez własnego animatora; `ColorScheme.error` = `gentle`, bo czerwień nie występuje w UI.
- 2026-11-24 · Model kafelka bez generatora kodu (ręczne fromJson/toJson); `Block` jako jedna płaska klasa; nieznany typ klocka pomijany, błędne pola kafelka rzucają FormatException · prościej niż freezed/json_serializable; stara apka przetrwa nowe klocki.
- 2026-11-24 · Kafelki small łączą się w pary tylko w obrębie swojej grupy (przypięte góra / zwykłe / uśpione / przypięte dół) · inaczej para mogłaby wyciągnąć kafelek „Bare minimum” z dołu albo uśpiony kafelek przed aktywne.
- 2026-11-24 · Ikony Phosphor jako własny plik czcionki (`assets/fonts/Phosphor-Bold.ttf`, MIT) + stałe `IconData` w `icons.dart`, bez pakietu `phosphor_flutter` · pakiet 2.1.0 nie kompiluje się na Flutter 3.50 (`IconData` jest final); wariant Bold zamiast Duotone, bo Duotone wymaga dwóch warstw.
- 2026-11-24 · Nunito w `assets/fonts` (4 grubości 400–700, OFL), nie przez google_fonts · działa offline i w testach golden.
- 2026-11-24 · „tintShadow = jasność −35%” liczone jako −0,35 lightness w HSL; góra gradientu +0,04 · najprostsza interpretacja specyfikacji.
- 2026-11-24 · Ciemny motyw: zamiast cieni jedna poświata `tint` +0,15 lightness, 22% krycia, blur 14 · spec mówi tylko „delikatna poświata krawędzi”.
- 2026-11-24 · Powitanie: 4–12 „Dzień dobry”, 12–18 „Cześć”, 18–22 „Dobry wieczór”, 22–4 „Spokojnej nocy” · spec mówi tylko „zależne od pory dnia”; granica 4:00 jak `day_rollover`.
- 2026-11-24 · Lista ikon ma 70 nazw (snake_case nazw Phosphor) + aliasy `dumbbell`/`gym`→`barbell`, `fridge`→`snowflake` · spec mówi „ok. 60”; `dumbbell` jest w przykładzie z 4.2, a Phosphor go nie ma.
- 2026-11-24 · Znak ukończenia ✓ rysowany ikoną Phosphor `check`, nie znakiem tekstowym · Nunito nie ma glifu U+2713.
- 2026-11-24 · Zbyt dużo treści w kafelku jest ucinane (pełna lista w widoku kafelka 4.6) · kafelki mają stałą wysokość z 4.5; wzrost przy dużej czcionce w 0.14.
- 2026-11-24 · Krzywa obrysu: 4 punkty pośrednie na odcinek leżące dokładnie na zaokrąglonym prostokącie + przesunięcia interpolowane Catmull–Rom, potem Catmull–Rom → Bezier · sama krzywa przez 32 punkty wybrzusza rogi o ~1,6 px, więc przy włączaniu/wyłączaniu symulacji kafelek by „przeskakiwał”.
- 2026-11-24 · Cienie kafelka rysuje `SoftTilePainter` (ścieżka + MaskFilter.blur) zamiast BoxDecoration · cień musi iść za odkształconym obrysem.
- 2026-11-24 · Fala „oddychania” urgent liczona analitycznie w painterze (2 fale na obwodzie), bez symulacji fizyki · symulacja chodziłaby bez przerwy i nie usypiała Tickera.
- 2026-11-24 · Wgniecenie na dotyk przez surowy `Listener` (od razu), haptyka po rozpoznaniu tapnięcia · w przewijanym pulpicie onTapDown przychodzi po ~100 ms, a haptyka przy każdym przewinięciu byłaby męcząca.
- 2026-11-24 · Siła przeciągania: cel przesunięcia = −normalna × (normalna·przyspieszenie) × 0,004 s² · spec podaje tylko proporcjonalność do przyspieszenia; do strojenia na telefonie.
- 2026-11-24 · Przeciągać można tylko aktywne nieprzypięte kafelki; kolejność liczona w tej grupie · przypięte mają stałe miejsce z 4.5, uśpione są zawsze na końcu.
- 2026-11-24 · Sprężynowe przesunięcie pozycji jako `AnimatedPositioned` 420 ms z `Curves.easeOutBack` · najprostsza „sprężyna” bez własnej symulacji pozycji; do oceny na telefonie.
- 2026-11-24 · Bez autoprzewijania pulpitu przy przeciąganiu do krawędzi (na razie) · nie ma tego w specyfikacji; dopisać, jeśli na telefonie okaże się potrzebne.
- 2026-11-24 · Panel kafelka ma własny `ScaffoldMessenger`, żeby pasek „Cofnij” był widoczny nad panelem; po „Schowaj kafelek” pasek pokazuje się na pulpicie · inaczej SnackBar byłby pod modalnym panelem.
- 2026-11-24 · „Zmień termin” i „Powiedz AI” w widoku kafelka dojdą, gdy będą terminy pozycji (etap 1) i chat (etap 2) · na danych przykładowych nie ma czego zmieniać.
- 2026-11-24 · Prosty ekran Ustawień już w etapie 0 (motyw + „Ogranicz ruch”), wejście ikoną zębatki obok powitania · zadanie 0.13 wymaga przełącznika w ustawieniach, a 0.3 nie miało gdzie pokazać wyboru motywu.
- 2026-11-24 · Przy większej czcionce wysokość wszystkich kafelków rośnie razem ze skalą tekstu (1–2×), a co się nie mieści, jest ukryte w całości (`FitColumn`) · prościej niż mierzenie treści każdego kafelka; brak uciętych wierszy pomaga też czytnikom ekranu.
- 2026-11-24 · Kontrast tekstu sprawdzany dokładnie z tokenów (także tła chipów i „Następne” jako mieszanka surface + tint), bez `textContrastGuideline` · ta wytyczna próbkuje piksele i myli dwa jasne tła z tekstem.
- 2026-11-24 · Przeciąganie kafelka wyłączone z semantyki; dla czytnika jest „Przesuń wyżej / niżej” w widoku kafelka · zgodnie z 5.4 i WCAG 2.5.7.
- 2026-11-24 · Testy bazy na zwykłym Postgresie (16) z małym shimem Supabase (`supabase/tests/setup/supabase_shim.sql`: schemat auth, role anon/authenticated/service_role, `auth.uid()` z JWT), uruchamiane `supabase/tests/run.sh`; testy jako zwykły SQL z `raise exception`, bez pgTAP · w środowisku nocnym nie ma Dockera (`supabase start`/`supabase test db` nie ruszą), a pgTAP nie jest zainstalowany; lokalny Supabase używa PG 17, więc warto raz puścić migracje przez `supabase db reset`.
- 2026-11-24 · Supabase CLI przez `npx supabase@3.3.0`, bez instalacji globalnej · zgodnie z zasadą „nic globalnie”.
- 2026-11-24 · Schemat z 9.2 podzielony na trzy migracje: tabele, RLS+indeksy, wyzwalacze · odpowiada zadaniom 1.1–1.3 i łatwiej je przeglądać.
- 2026-11-24 · Indeks `(user_id)` pomijam na tabelach, gdzie klucz główny lub unikalny już zaczyna się od `user_id` (tiles, metrics, messages, reminders, ai_usage; profiles po id) · taki indeks wystarcza politykom RLS, a dubel tylko spowalnia zapisy.
- 2026-11-24 · Logowanie e-mailem przez 6-cyfrowy kod (OTP), nie magic link · nie wymaga konfiguracji deep linków; szablon maila musi zawierać `{{ .Token }}`.
- 2026-11-24 · Konfiguracja przez `--dart-define-from-file=../.env` zamiast pakietu dotenv · klucz publikowalny i tak jest jawny, a plik nie trafia do assetów; bez URL apka działa w trybie demo na danych przykładowych.
- 2026-11-24 · „Kontynuuj z Apple” tylko na iOS; Google tylko gdy jest GOOGLE_WEB_CLIENT_ID · Apple na Androidzie wymaga dodatkowego Service ID i webowego flow; App Store wymaga Apple, gdy jest Google.
- 2026-11-24 · Ekran logowania w `features/onboarding` · spec 8.4 nie ma osobnego katalogu na logowanie, a to początek onboardingu.
