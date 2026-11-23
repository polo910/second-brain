# Second Brain — zasady pracy dla Claude

Aplikacja mobilna (Flutter + Supabase) budowana etapami według `docs/spec.md`.
Postęp i kolejne zadania są w `PROGRESS.md`.

## Start każdej sesji

1. Przeczytaj ten plik i `PROGRESS.md`.
2. Weź pierwsze nieodhaczone zadanie (`- [ ]`) z bieżącego etapu.
3. Ze `docs/spec.md` czytaj tylko sekcje podane przy zadaniu (szukaj nagłówka, np. `### 4.1`).
   Nie wczytuj całej specyfikacji naraz — ma ponad 90 tys. znaków.

## Jak pracować

- Jedno zadanie naraz. Zrób je do końca, zanim weźmiesz następne.
- Przed zamknięciem zadania uruchom `flutter analyze` i `flutter test` (a od etapu 1 także testy w `supabase/tests`).
  Zadanie jest zrobione tylko wtedy, gdy oba przechodzą bez błędów.
- Po każdym zrobionym zadaniu:
  1. odhacz je w `PROGRESS.md` i dopisz jedną linię do sekcji „Dziennik” (data, co zrobione, uwagi),
  2. zrób commit z opisową wiadomością (`etap0: tokeny i 5 motywów + test kontrastu`),
  3. zrób push.
- Jeśli zadanie nie wychodzi po 3 podejściach: cofnij niedokończone zmiany (`git checkout .`),
  opisz problem w sekcji „Blokery” w `PROGRESS.md`, zrób commit i przejdź do następnego zadania.
- Decyzje, które specyfikacja zostawia otwarte („np.”), podejmuj najprościej i zapisuj w `docs/decisions.md`
  (jedna linia: data, decyzja, powód).
- Gdy bieżący etap jest skończony, rozbij następny etap z sekcji 13 specyfikacji na małe zadania
  (każde na 20–40 minut, każde z testem) i dopisz je do `PROGRESS.md` przed rozpoczęciem pracy.

## Praca bez nadzoru (sesje nocne)

- Pracujesz na gałęzi `night`. Nigdy nie rób push na `main` i nie rób force push.
- Nie pytaj o zgodę ani o wybór — wybierz rozsądnie i zapisz decyzję w `docs/decisions.md`.
- Nie zmieniaj `docs/spec.md`. Jeśli znajdziesz w niej błąd albo sprzeczność, opisz go w „Blokerach”.
- Nie instaluj niczego globalnie poza tym, co jest potrzebne do zbudowania i testów projektu.
- Wygląd i płynność oceni człowiek na telefonie. Ty piszesz testy (widget, golden, jednostkowe),
  a w dzienniku zaznaczasz, co trzeba obejrzeć ręcznie.

## Kod

- Prosto i czytelnie, bez nadmiarowych abstrakcji. Mniej warstw, jasne nazwy.
- Kod, nazwy w bazie i commity po angielsku. Interfejs po polsku, teksty przez i18n (`lib/l10n`).
- Struktura katalogów jak w sekcji 8.4 specyfikacji.
- Kontrakty z sekcji 4.2, 8.5, 9 i 10.2 są wiążące. Zmiana jednego = zmiana wszystkich miejsc + wpis w `docs/decisions.md`.

## Sekrety

- Nigdy nie zapisuj kluczy API, haseł ani kluczy Supabase innych niż publikowalny w repozytorium.
- Konfiguracja lokalna w `.env` (w `.gitignore`); w repo tylko `.env.example` z pustymi wartościami.
