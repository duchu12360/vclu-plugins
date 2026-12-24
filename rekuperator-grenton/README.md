# Rekuperator Grenton

Rekuperator wentylacyjny podłączony do **CLU Grenton** (bramka Modbus
INO-288-D-01): temperatury kanałów, wilgotność, filtr, przepływy oraz
sterowanie włączaniem i trybem pracy.

Plugin czyta obiekty `GATE_MODBUS` z rejestru vCLU (`_:get("CLU…​.MOD…")`)
i wystawia je jako sensory. Nic nie łączy się z internetem — potrzebne jest
tylko to, że vCLU widzi dany CLU.

## Konfiguracja

| Pole | Domyślnie | Znaczenie |
|------|-----------|-----------|
| `clu` | `CLU501000171` | nazwa CLU w vCLU, na którym są obiekty Modbus rekuperatora |
| `interval` | `60` | co ile sekund odczytywać (10–3600) |
| `deltaSzyba` | `1.0` | poprawka odzysku ciepła dla okien (1.0 = okna trzyszybowe) |

## Obiekty Modbus, których szuka plugin

| Obiekt | Co to jest |
|--------|------------|
| `MOD0800` | temperatura panelu |
| `MOD1571` | temperatura nawiewu |
| `MOD2232` | wilgotność względna |
| `MOD3076` | zatkanie filtra (%) |
| `MOD3697` | stan (zapis: 2 = ON, 0 = OFF) |
| `MOD5215` | przepływ wywiewu (%) |
| `MOD5578` | przepływ nawiewu (%) |
| `MOD6483` | tryb pracy (zapis: 2 = normalny, 4 = turbo) |
| `MOD6905` | temperatura na zewnątrz |
| `MOD8223` | temperatura wyciągu |
| `MOD9218` | wilgotność z panelu |

Brakujące obiekty są po prostu pomijane — plugin nie przerywa pracy.

## Sensory (expose API)

| ID | Jednostka | Znaczenie |
|----|-----------|-----------|
| `supplyTemp` | °C | temperatura nawiewu |
| `extractTemp` | °C | temperatura wyciągu |
| `outdoorTemp` | °C | temperatura na zewnątrz |
| `exhaustTemp` | °C | temperatura wyrzutni (liczona) |
| `panelTemp` | °C | temperatura panelu |
| `humidity` | % | wilgotność względna |
| `panelHumidity` | % | wilgotność z panelu |
| `filter` | % | zatkanie filtra |
| `supplyFlow` | % | przepływ nawiewu |
| `extractFlow` | % | przepływ wywiewu |
| `heatRecovery` | % | odzysk ciepła (liczony) |
| `on` | 0/1 | czy rekuperator pracuje |
| `ready` | 0/1 | czy jest już odczyt |

Sterowania: `power` (switch: 0/1) i `mode` (number: 2 = normalny, 4 = turbo).
`mode` jest jednocześnie sensorem i sterowaniem — jedno ID, jak w innych pluginach.

## Expose

```lua
local rek = Plugin.getPlugin("@vclu/rekuperator-grenton")

expose(rek:get("supplyTemp"), "temperature", {
    name = "Rekuperator nawiew", unit = "°C", readonly = true
})
expose(rek:get("heatRecovery"), "number", {
    name = "Odzysk ciepła", unit = "%", readonly = true
})
expose(rek:get("power"), "switch", { name = "Rekuperator" })
```

## Liczenie

- **pracuje**: `przepływ nawiewu > 0` (obiekt `MOD3697` nie raportuje wartości).
- **odzysk ciepła**: `(nawiew − zewnątrz) / (wyciąg − zewnątrz)`, minus
  `deltaSzyba × 1%`, przycięte do 0–100%.
- **wyrzutnia**: `wyciąg − (nawiew − zewnątrz)`.

## Zdarzenia

`rekuperator:updated` (throttle 60 s) i `rekuperator:error`.
