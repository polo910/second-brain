# Decyzje

(data · decyzja · powód)

- 2026-11-23 · Identyfikator aplikacji oparty na org `com.secondbrain`, nazwa pakietu `second_brain` · spec go nie podaje; przed publikacją w sklepach trzeba potwierdzić docelowy identyfikator.
- 2026-11-23 · Katalogi `supabase/` i `evals/` powstaną w zadaniach, które ich używają (1.1, etap 2) · zadanie 0.1 obejmuje tylko projekt Flutter.
- 2026-11-24 · Wybór motywu na razie tylko w pamięci (Riverpod), bez zapisu · zapis dojdzie z ustawieniami/profilem w etapie 1; brak ekranu wyboru do czasu ustawień.
- 2026-11-24 · Animację motywu robi `MaterialApp` (themeAnimationDuration 400 ms), tokeny jako `ThemeExtension` · najprostsza droga, bez własnego animatora; `ColorScheme.error` = `gentle`, bo czerwień nie występuje w UI.
- 2026-11-24 · Model kafelka bez generatora kodu (ręczne fromJson/toJson); `Block` jako jedna płaska klasa; nieznany typ klocka pomijany, błędne pola kafelka rzucają FormatException · prościej niż freezed/json_serializable; stara apka przetrwa nowe klocki.
- 2026-11-24 · Kafelki small łączą się w pary tylko w obrębie swojej grupy (przypięte góra / zwykłe / uśpione / przypięte dół) · inaczej para mogłaby wyciągnąć kafelek „Bare minimum” z dołu albo uśpiony kafelek przed aktywne.
