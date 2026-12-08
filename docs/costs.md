# Koszty AI — jak czytać `ai_usage` (spec 12)

Każde wywołanie modelu dopisuje się do `ai_usage` (użytkownik × dzień UTC × model × cel).
Cele: `chat`, `photo` (wiadomość ze zdjęciem lodówki), `quick_add`, `refresh`, `digest`.
`input_tokens` nie zawiera tokenów czytanych z cache — rozmiar promptu to `input + cached`.

## Raport (SQL Editor albo klucz sekretny)

```sql
-- dzień × model × cel: użytkownicy, żądania, tokeny, udział cache
select * from ai_usage_report(current_date - 7, current_date);

-- 10 użytkowników z największym zużyciem (id, bez treści)
select * from ai_usage_top_users(current_date - 30, current_date, 10);
```

Obie funkcje działają tylko dla `service_role` (nie dla użytkowników apki).

## Co sprawdzić po wdrożeniu

1. **Cache promptu** (10.3): `cache_share` dla `chat` powinien być wysoki (stały prompt + definicje narzędzi
   to większość promptu). Bliski 0 = cache nie trafia: sprawdzić minimalną długość prefiksu modelu
   i czy nic zmiennego nie trafiło do promptu systemowego.
2. **Tokeny na żądanie** (`tokens_per_request`): punkt wyjścia ze specyfikacji to 3–4 tys. prefiksu
   + 1–2 tys. kontekstu + < 200 odpowiedzi. Dużo więcej = rośnie kontekst (historia, fakty, spiżarnia).
3. **Mocny model**: `photo`, `digest` i plan dnia powinny być małą częścią żądań; reszta na szybkim.
4. **Limity** (12): 10 wiadomości/min i 150/dobę, 60 szybkich wpisów/h, 10 zdjęć/dobę. Jeśli ktoś
   w `ai_usage_top_users` stale dobija do limitu — przejrzeć, czy to normalne użycie, czy pętla w apce.
5. **Nieaktywni**: po 7 dniach bez otwarcia apki `refresh` i `digest` nie wołają modelu — ich wiersze
   `refresh`/`digest` powinny znikać.

## Koszt na osobę

Ceny modeli się zmieniają, więc nie są zapisane w bazie. Koszt = suma po modelach:
`input_tokens × cena wejścia + cached_tokens × cena odczytu z cache + output_tokens × cena wyjścia`,
podzielona przez liczbę aktywnych użytkowników z tego okresu. Ceny wziąć z aktualnego cennika dostawcy.
