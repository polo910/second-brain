// Fixed user state the eval cases refer to (ids, tiles, routines).
// Same shape as the real context from context.ts, but static, so a run
// does not need a database. Today: Monday 2026-11-30.

import { calendar } from "../supabase/functions/_shared/context.ts";

export const today = "2026-11-30";

export const ids = {
  tileToday: "00000000-0000-4000-8000-000000000001",
  tileBare: "00000000-0000-4000-8000-000000000002",
  tileShopping: "00000000-0000-4000-8000-000000000003",
  tileGym: "00000000-0000-4000-8000-000000000004",
  tileIdeas: "00000000-0000-4000-8000-000000000005",
  itemLaundry: "00000000-0000-4000-8000-000000000011",
  itemBills: "00000000-0000-4000-8000-000000000012",
  itemMilk: "00000000-0000-4000-8000-000000000013",
  itemBatteries: "00000000-0000-4000-8000-000000000014",
  routineTeeth: "00000000-0000-4000-8000-000000000021",
  routineHair: "00000000-0000-4000-8000-000000000022",
  routineGym: "00000000-0000-4000-8000-000000000023",
  eventMom: "00000000-0000-4000-8000-000000000031",
  factDog: "00000000-0000-4000-8000-000000000041",
};

export const fixtureContext = `## Użytkownik
imię: Ola · język: pl · strefa: Europe/Warsaw
teraz: poniedziałek ${today}, 10:00 (doba zaczyna się o 04:00)
pobudka 08:00, wieczór od 19:30, podsumowanie 21:00, cisza nocna 22:30–07:30
główny blok dnia: brak

## Kalendarz (14 dni)
${calendar(today)}

## Kafelki
- ${ids.tileToday} key=today „Na dziś” [active, medium, przypięty top] status, progress(today), checklist(today)
- ${ids.tileShopping} key=shopping „Zakupy” [active, medium] chips(items tile shopping)
- ${ids.tileGym} key=gym „Siłownia” [active, medium] status, checklist(routines tile)
- ${ids.tileIdeas} key=ideas „Pomysły” [active, small] checklist(items tile)
- ${ids.tileBare} key=bare_minimum „Bare minimum” [active, medium, przypięty bottom] progress(routines bare_minimum), checklist(routines bare_minimum)

## Otwarte na dziś
- ${ids.itemLaundry} „Pranie” (task)
- ${ids.itemBills} „Zapłacić rachunki” (task, od 2026-11-28)

## Rutyny
- ${ids.routineTeeth} „Mycie zębów” (fixed FREQ=DAILY, godz. 08:30, następny ${today}, bare minimum)
- ${ids.routineHair} „Mycie włosów” (co 2 dni, godz. 19:30, następny 2026-12-01)
- ${ids.routineGym} „Trening” (3× w tygodniu, kafelek ${ids.tileGym})

## Wydarzenia (14 dni)
- ${ids.eventMom} „Urodziny mamy” 2026-12-05 (co roku)

## Metryki
brak

## Zapamiętane fakty
- ${ids.factDog} Ma psa Burka

## Numery wsparcia
- 800 70 2222 — Centrum Wsparcia dla osób w kryzysie psychicznym (całodobowo)
- 116 123 — telefon wsparcia emocjonalnego dla dorosłych
- 112 — w zagrożeniu życia

## Pozycje w kafelku Zakupy
- ${ids.itemMilk} „mleko” (shopping)

## Pozycje w kafelku Pomysły
- ${ids.itemBatteries} „Kupić baterie” (idea)`;
