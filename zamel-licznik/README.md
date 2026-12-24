# Licznik ZAMEL (Supla)

Licznik energii **ZAMEL MEW-01** czytany przez **Supla Direct Links** — bez
logowania i bez tokena. Plugin liczy energię dziś / miesiąc / rok z
narastającego licznika kWh i zapisuje punkty historii.

## Konfiguracja

| Pole | Domyślnie | Znaczenie |
|------|-----------|-----------|
| `directUrl` | — | adres Direct Link licznika, np. `http://192.168.1.50/direct/1/abc/read` |
| `interval` | `30` | co ile sekund odczytywać (5–3600) |
| `price` | `0` | cena za kWh (0 = nie licz kosztu) |

## Co plugin czyta

Supla oddaje listę faz. Plugin **sumuje** fazy (moc, prąd, liczniki kWh) i
uśrednia napięcie oraz częstotliwość:

| Pole Supla | Sensor |
|------------|--------|
| `powerActive` | `power` (W) |
| `current` | `current` (A) |
| `voltage` | `voltage` (V) |
| `frequency` | `frequency` (Hz) |
| `totalForwardActiveEnergy` | `energy` (kWh, narastający) |
| `totalReverseActiveEnergy` | `reverseEnergy` (kWh, narastający) |

## Sensory (expose API)

| ID | Jednostka | Znaczenie |
|----|-----------|-----------|
| `power` | W | moc czynna (suma faz) |
| `current` | A | prąd |
| `voltage` | V | napięcie (średnia faz) |
| `frequency` | Hz | częstotliwość |
| `energy` | kWh | licznik pobranej energii |
| `reverseEnergy` | kWh | licznik oddanej energii |
| `today` / `month` / `year` | kWh | energia pobrana w okresie |
| `todayReverse` / `monthReverse` / `yearReverse` | kWh | energia oddana w okresie |
| `costToday` / `costMonth` / `costYear` | | koszt wg `price` |
| `connected` | 0/1 | czy licznik odpowiada |
| `ready` | 0/1 | czy jest już odczyt |

## Expose

```lua
local z = Plugin.getPlugin("@vclu/zamel-licznik")

expose(z:get("today"), "number", { name = "Energia dziś", unit = "kWh", readonly = true })
expose(z:get("year"), "number", { name = "Energia rok", unit = "kWh", readonly = true })
expose(z:get("power"), "number", { name = "Moc", unit = "W", readonly = true })
```

## Historia i wykresy

Punkty historii są **skumulowane** (licznik narastający) — w dashboardzie liczy
się je przez `agg = "delta"`:

```lua
local z = Plugin.getPlugin("@vclu/zamel-licznik")

s:bars("bd_p", "POBRANA — OSTATNIE 30 DNI",
    function() return z:getHistory("day") end,
    { range = "30d", bucket = "1d", agg = "delta", unit = "kWh", decimals = 2 })
```

`getHistory(kind, series)`: `kind` = `"day"` / `"month"` / `"year"`,
`series` = `"forward"` (domyślnie) lub `"reverse"`. Zwraca listę
`{ t = unix, v = licznik kWh }`. Historia jest w KV pluginu: 800 dni,
120 miesięcy, 20 lat.

## Zachowanie

- licznik `0` z Supla (licznik offline) nie zeruje okresów — zostaje ostatni odczyt;
- licznik, który cofa się w dół (wymiana lub reset), zaczyna okresy od nowa;
- nowa doba / miesiąc / rok: wartość okresu wraca do 0.

## Zdarzenia

`zamel-licznik:updated` (throttle 60 s) i `zamel-licznik:error`.
