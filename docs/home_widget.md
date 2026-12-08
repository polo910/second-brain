# Widget systemowy „Na dziś” — część natywna (do zrobienia ręcznie)

Apka już zapisuje dane widgetu (`app/lib/data/today_widget.dart`) po każdej zmianie
w lokalnej bazie, przez wtyczkę `home_widget`. Brakuje tylko układów natywnych.

## Dane (klucze)

| Klucz | Typ | Znaczenie |
|---|---|---|
| `today_day` | String `YYYY-MM-DD` | doba użytkownika (z `day_rollover`), dla której liczono |
| `today_done` | int | zrobione dziś (zadania + rutyny na dziś) |
| `today_total` | int | wszystkie na dziś |
| `today_next` | String? | pierwsza niezrobiona rzecz; `null` = wszystko zrobione |

Gdy `today_day` jest starsze niż dzisiejsza doba (apka nie była otwierana), widget
pokazuje „Otwórz apkę, żeby odświeżyć” zamiast starych liczb.

## Android

1. `android/app/src/main/res/layout/today_widget.xml` — tytuł „Na dziś”, pasek postępu
   (`today_done`/`today_total`), tekst następnej rzeczy albo „Wszystko zrobione”.
2. `res/xml/today_widget_info.xml` (`minWidth` 2 komórki, `updatePeriodMillis="0"`).
3. Klasa `com.secondbrain.second_brain.TodayWidgetProvider` dziedzicząca po
   `HomeWidgetProvider` (czyta `widgetData.getInt("today_done", 0)` itd.).
4. `<receiver>` w `AndroidManifest.xml` z `APPWIDGET_UPDATE` i metadanymi z pkt 2.

Nazwa klasy musi się zgadzać z `DeviceTodayWidgetStore.androidName`.

## iOS

1. Xcode → nowy target *Widget Extension* o `kind` = `TodayWidget`
   (`DeviceTodayWidgetStore.iOSName`), SwiftUI.
2. App Group `group.com.secondbrain.secondBrain` w Runner i w rozszerzeniu
   (`DeviceTodayWidgetStore.appGroupId`); czytanie przez
   `UserDefaults(suiteName:)`.
3. Kolory z motywu Pudrowy/Ciemny (tokeny z `lib/theme/tokens.dart`), font Nunito.

Po zmianie identyfikatorów aplikacji (Blokery, `docs/release.md`) zmień też App Group
i pakiet klasy Androida.
