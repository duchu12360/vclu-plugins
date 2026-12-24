# Energy Periods

Energia **dziś / miesiąc / rok** i punkty historii z licznika energii.

Plugin czyta licznik zużycia (kWh) z innego pluginu — np.
[`@vclu/supla-power-meter`](../supla-power-meter/) — i pamięta jego wartość na
początku bieżącej doby, miesiąca i roku. Różnica to energia zużyta w tym
okresie. Wartości okresów wracają do 0 po północy / 1. dnia miesiąca / 1 stycznia.

## Konfiguracja

| Pole | Domyślnie | Znaczenie |
|------|-----------|-----------|
| `sourcePlugin` | `@vclu/supla-power-meter` | plugin licznika |
| `forwardSensor` | `energy` | sensor energii pobranej |
| `reverseSensor` | `reverseEnergy` | sensor energii oddanej (puste = brak) |
| `price` | `0` | cena za kWh (0 = nie licz kosztu) |
| `interval` | `60` | co ile sekund przeliczać |

## Sensory (expose API)

| ID | Jednostka | Znaczenie |
|----|-----------|-----------|
| `today` | kWh | energia pobrana dziś |
| `month` | kWh | energia pobrana w tym miesiącu |
| `year` | kWh | energia pobrana w tym roku |
| `todayReverse` | kWh | energia oddana dziś |
| `monthReverse` | kWh | energia oddana w tym miesiącu |
| `yearReverse` | kWh | energia oddana w tym roku |
| `costToday` | | koszt pobranej energii dziś |
| `costMonth` | | koszt pobranej energii w tym miesiącu |
| `costYear` | | koszt pobranej energii w tym roku |
| `ready` | 0/1 | czy plugin ma odczyt |

## Expose

```lua
local ep = Plugin.getPlugin("@vclu/energy-periods")

expose(ep:get("today"), "number", {
    name = "Energia dziś", unit = "kWh", readonly = true,
    device_class = "energy", state_class = "measurement"
})
expose(ep:get("month"), "number", { name = "Energia miesiąc", unit = "kWh", readonly = true })
expose(ep:get("year"), "number", { name = "Energia rok", unit = "kWh", readonly = true })
```

## Wykresy w dashboardzie

Punkty historii są **skumulowane** (licznik narastający), więc wykres liczy
różnicę między punktami przez `agg = "delta"`:

```lua
local ep = Plugin.getPlugin("@vclu/energy-periods")

s:bars("bd_p", "POBRANA — OSTATNIE 30 DNI",
    function() return ep:getHistory("day") end,
    { range = "30d", bucket = "1d", agg = "delta", unit = "kWh", decimals = 2 })

s:bars("bm_p", "POBRANA — MIESIĄCE",
    function() return ep:getHistory("month") end,
    { range = "366d", bucket = "1mo", agg = "delta", unit = "kWh", decimals = 1 })

s:bars("bd_o", "ODDANA — OSTATNIE 30 DNI",
    function() return ep:getHistory("day", "reverse") end,
    { range = "30d", bucket = "1d", agg = "delta", unit = "kWh", decimals = 2 })
```

`getHistory(kind, series)`:

- `kind` — `"day"` (domyślnie), `"month"`, `"year"`
- `series` — `"forward"` (domyślnie) lub `"reverse"`
- zwraca `{ { t = unix seconds, v = licznik kWh }, ... }`

Punkty dnia mają `t` ustawione na 23:59 danego dnia (żeby słupek trafił w
właściwy dzień), punkty miesiąca na 1. dzień o 00:00, punkty roku na 1 stycznia.

## Metody

```lua
ep:getToday() / getMonth() / getYear()
ep:getTodayReverse() / getMonthReverse() / getYearReverse()
ep:getCostToday() / getCostMonth() / getCostYear()
ep:getHistory(kind, series)
ep:getData()
ep:isReady()
ep:refresh()
```

## Zachowanie

- **Licznik 0** (licznik offline — Supla odpowiada bez faz) to nie licznik
  wyzerowany: plugin trzyma ostatni odczyt.
- **Licznik w dół** (wymieniony licznik) — okresy startują od nowego licznika
  i wartości wracają do 0.
- **Brak odczytu** — ostatnie wartości zostają, okres się nie zmienia.
- **Brak sensora** — `today`/`month`/`year` są `nil` do pierwszego odczytu
  (żeby HA z `state_class = total_increasing` nie policzył skoku od 0).
