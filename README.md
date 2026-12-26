# vCLU — dashboardy (PANELE, REKUPERACJA, POMPA, ZAMEL, STACJA POGODY)

Moje dashboardy vCLU w jednym repo, podzielone na foldery wg funkcji.

## Struktura

```
vclu-plugins/
├── wspolne/
│   └── jasnosc.lua              # moduł wspólny: tryb jasny/ciemny (JASNOSC_TRYB 0/1/2)
├── panele/
│   ├── page_panele6.lua         # dashboard PANELE (id: panele_6)
│   └── media/                   # tapety dashboardu PANELE
├── rekuperacja/
│   ├── page_rekuperacja4.lua    # dashboard REKUPERACJA (id: rekuperacja_4)
│   └── media/                   # tapety (rekuperacja4_tlo / _jasne)
├── pompa/
│   ├── page_pompa5.lua          # dashboard POMPA (id: pompa_5)
│   └── media/                   # tapety (pompa_tlo / _jasne)
├── zamel/
│   ├── page_zamel.lua           # dashboard ZAMEL (id: zamel)
│   ├── zamel.lua                # moduł: liczniki energii (Supla) + persist
│   └── zamelhist.lua            # moduł: historia liczników (814 dni)
└── pogoda/
    ├── page_pogoda3.lua         # dashboard STACJA POGODY (id: pogoda_3), 2 sekcje
    ├── pogoda2_show.lua         # moduł: przełącznik 2. sekcji (POGODA2_OPEN)
    └── media/                   # tapety (pogoda3_tlo, pogoda2_tlo + _jasne)
```

## Jak to wgrać do vCLU

Pliki z `modules/` idą do katalogu `modules/` na urządzeniu, a dashboardy do
`modules/dashboards/imported/`:

| plik w repo | miejsce w vCLU |
| --- | --- |
| `wspolne/jasnosc.lua` | `modules/jasnosc.lua` |
| `panele/page_panele6.lua` | `modules/dashboards/imported/page_panele6.lua` |
| `rekuperacja/page_rekuperacja4.lua` | `modules/dashboards/imported/page_rekuperacja4.lua` |
| `pompa/page_pompa5.lua` | `modules/dashboards/imported/page_pompa5.lua` |
| `zamel/page_zamel.lua` | `modules/dashboards/imported/page_zamel.lua` |
| `zamel/zamel.lua` | `modules/zamel.lua` |
| `zamel/zamelhist.lua` | `modules/zamelhist.lua` |
| `pogoda/page_pogoda3.lua` | `modules/dashboards/imported/page_pogoda3.lua` |
| `pogoda/pogoda2_show.lua` | `modules/pogoda2_show.lua` |

Każdy dashboard musi być jeszcze dopisany w `modules/dashboards/imported/init.lua`:

```lua
Wire.load("dashboards/imported/page_rekuperacja4")
Wire.load("dashboards/imported/page_pompa5")
Wire.load("dashboards/imported/page_panele6")
Wire.load("dashboards/imported/page_zamel")
Wire.load("dashboards/imported/page_pogoda3")
```

## Media (tapety)

Tapety są w `media/` w każdym folderze i wgrywa się je w vCLU pod nazwami
używanymi w scenach (`media:<nazwa>`):

- rekuperacja: `rekuperacja4_tlo`, `rekuperacja4_tlo_jasne` (715×675)
- panele: `panele2_tlo`, `panele2_tlo_jasne`
- pompa: `pompa_tlo`, `pompa_tlo_jasne` (880×1940)
- pogoda: `pogoda3_tlo`, `pogoda3_tlo_jasne` (583×497), `pogoda2_tlo`, `pogoda2_tlo_jasne` (440×470)

## Filmy demonstracyjne

- [filmik.mp4](filmik.MP4)
- [filmik 2.mp4](filmik%202.MP4)

## Motyw jasny/ciemny

`wspolne/jasnosc.lua` tworzy VirtualNumber `JASNOSC_TRYB` (0 = automat 6:00–18:00,
1 = dzień, 2 = noc). Dashboardy czytają go przez `require("jasnosc")`.
Po zmianie trybu odśwież stronę — motyw wczyta się od nowa.
