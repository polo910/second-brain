# Formularze prywatności w sklepach (spec 12)

Źródło prawdy: [`data_inventory.json`](data_inventory.json) (test pilnuje, żeby obejmował każdą tabelę
z eksportu). Ten plik to gotowe odpowiedzi do przeklejenia. **Przed wysłaniem sprawdzić z prawnikiem**
razem z polityką prywatności — to opis techniczny, nie opinia prawna.

## Wspólne odpowiedzi

- Śledzenie (tracking) między aplikacjami/stronami: **nie**. Reklamy: **nie**. Sprzedaż danych: **nie**.
- Szyfrowanie w transmisji: **tak** (HTTPS do Supabase, dostawcy AI i FCM).
- Usunięcie konta: **w aplikacji** (Ustawienia → Usuń konto) oraz — wymóg Google Play — **link WWW**
  do prośby o usunięcie (do przygotowania, patrz `release.md`).
- Wszystkie dane są **powiązane z kontem** użytkownika (linked to the user).
- Kategoria wiekowa: **18+**.
- Treść wpisywana swobodnie (chat, zadania) może zawierać dane o zdrowiu, jeśli użytkownik sam je poda
  (12, art. 9 RODO). Apka o nie nie pyta; zgoda na AI obejmuje takie treści. Pomiary (waga, sen,
  ciężary) deklarujemy jako Health & Fitness.

## App Store — App Privacy

| Typ danych | Zbierane | Cel | Powiązane z użytkownikiem |
| --- | --- | --- | --- |
| Contact Info › Email Address | tak (logowanie) | App Functionality | tak |
| Contact Info › Name | opcjonalnie (imię w profilu) | App Functionality | tak |
| User Content › Photos or Videos | tak (zdjęcie lodówki, 30 dni) | App Functionality | tak |
| User Content › Other User Content | tak (rozmowa, zadania, rutyny, wydarzenia, spiżarnia, fakty; opcjonalnie wydarzenia z kalendarza telefonu wysyłane do AI) | App Functionality | tak |
| Health & Fitness › Fitness / Health | opcjonalnie (pomiary: ciężary, masa ciała, sen, energia) | App Functionality | tak |
| Identifiers › User ID | tak (konto) | App Functionality | tak |
| Identifiers › Device ID | tak (token push) | App Functionality | tak |
| Usage Data › Product Interaction | tak (licznik żądań AI) | App Functionality, Analytics | tak |

Wytyczna 5.1.2(i): przed pierwszym wysłaniem danych do AI jest osobny ekran zgody z nazwą dostawcy
(etap 2, `ai_consent.dart`).

## Google Play — Data safety

| Kategoria › typ | Zbierane / udostępniane | Cel | Opcjonalne |
| --- | --- | --- | --- |
| Personal info › Email address | zbierane | Account management, App functionality | nie |
| Personal info › Name | zbierane | App functionality | tak |
| Personal info › User IDs | zbierane | Account management | nie |
| Photos and videos › Photos | zbierane, przetwarzane przez dostawcę AI | App functionality | tak |
| Messages › Other in-app messages | zbierane, przetwarzane przez dostawcę AI | App functionality | nie |
| App activity › Other user-generated content | zbierane, przetwarzane przez dostawcę AI | App functionality | nie |
| App activity › App interactions | zbierane (licznik AI) | Analytics, App functionality | nie |
| Health and fitness › Fitness info / Health info | zbierane, przetwarzane przez dostawcę AI | App functionality | tak |
| Calendar › Calendar events | przetwarzane przez dostawcę AI (przy wiadomości, bez zapisu na serwerze) | App functionality | tak |
| Device or other IDs | zbierane (token push) | App functionality | tak |

„Udostępnianie” (sharing) w rozumieniu Google nie obejmuje podprocesorów działających w naszym imieniu
(Supabase, dostawca LLM z DPA, FCM) — zaznaczyć „przetwarzane przez dostawców usług”. Od lipca 2026 r.
Google Play wprost obejmuje integracje z zewnętrzną AI: w polityce prywatności wymienić dostawcę LLM.

## Podprocesorzy (do polityki prywatności)

Supabase (baza, pliki, logowanie; region UE) · dostawca LLM (wiadomości, kontekst, zdjęcia, wydarzenia z kalendarza telefonu po włączeniu; bez
trenowania, DPA) · Google FCM i Apple APNs (powiadomienia push; tytuł powiadomienia, chyba że włączone
„Ukryj treść powiadomień”) · narzędzie do błędów, jeśli zostanie dodane.
