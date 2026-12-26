-- STACJA POGODY 3 — tlo z media library (pogoda3_tlo, tapeta v3) + wartosci na wierzchu.
-- Wszystkie wspolrzedne w jednostkach tla 583x497.

-- Motyw wg pory dnia: jasny 6:00-18:00, ciemny 18:00-6:00 (vCLU przelicza co minute)
local _godzina = (function()
    local ok, h = pcall(function() return os.date("*t").hour end)
    if ok and type(h) == "number" then return h end
    return 12
end)()
local _jasnosc_mod = require("jasnosc")
local _pogoda_show = require("pogoda2_show")
local function _motyw(d)
    return {
        accent = d and "#1FA88E" or "#27C2A8",
        background = d and "#F2F5F8" or "#141A21",
        cardBg = d and "#FFFFFF" or "#1B2430",
        text = d and "#141A21" or "#E6EDF3",
    }
end

local function nval(name)
    local ok, v = pcall(function()
        return Wire.variable("CLU521000483", name)()
    end)
    if not ok or v == nil then return nil end
    return tonumber(tostring(v))
end

local function kierunekNazwa(d)
    if d == nil then return "-" end
    local r = ((d % 360) + 360) % 360
    local i = math.floor((r + 22.5) / 45) % 8
    local n = { "N", "NE", "E", "SE", "S", "SW", "W", "NW" }
    return n[i + 1]
end

local function uviZlx(lx)
    if lx == nil or lx <= 0 then return 0 end
    local u = lx / 30000
    if u > 12 then u = 12 end
    return u
end

local function strval(name)
    local ok, v = pcall(function()
        return Wire.variable("CLU521000483", name)()
    end)
    if not ok or v == nil then return "" end
    return tostring(v)
end

local function punktRosy(t, rh)
    if t == nil or rh == nil then return nil end
    if rh <= 0 then rh = 1 end
    local a, b = 17.27, 237.7
    local g = (a * t) / (b + t) + math.log(rh / 100)
    return (b * g) / (a - g)
end

local function opisUV(u)
    if u == nil then return "-" end
    if u < 0.5 then return "Brak promieniowania" end
    if u < 3 then return "Niski" end
    if u < 6 then return "Średni" end
    if u < 8 then return "Wysoki" end
    if u < 11 then return "Bardzo wysoki" end
    return "Ekstremalny"
end

local function opisWilg(rh)
    if rh == nil then return "-" end
    if rh < 30 then return "Bardzo sucho" end
    if rh < 50 then return "Sucho" end
    if rh < 70 then return "W normie" end
    if rh < 85 then return "Wysoka" end
    return "Bardzo wysoka (mgła)"
end

local function opisCis(c)
    if c == nil then return "" end
    if c < 995 then return "Bardzo niskie" end
    if c < 1005 then return "Niskie" end
    if c < 1015 then return "Stabilne" end
    if c < 1025 then return "Wysokie" end
    return "Bardzo wysokie"
end

Dashboard.dynamic("pogoda_3", function(s)
    local _dzien = _jasnosc_mod.dzien()
    s:name("STACJA POGODY")
    s:auth("session")
    s:remote()
    s:theme(_motyw(_dzien))
    s:tabGroup("ŁUKASZ_finał")

s:section("")

s:scene("pogoda3", "", function(sc)
    sc:size(583, 497)

    -- tlo (tapeta): dzien = jasna, noc = ciemna
    sc:image{ href = _dzien and "media:pogoda3_tlo_jasne" or "media:pogoda3_tlo", x = 0, y = 0, w = 583, h = 497 }

    -- kolory tekstow zalezne od pory dnia
    local T1 = _dzien and "#0f1b2d" or "#ffffff"   -- wartosci glowne
    local T2 = _dzien and "#3f5266" or "#c7d4e0"   -- etykiety
    local T3 = _dzien and "#1a7a86" or "#7fb6d9"   -- akcenty
    local T4 = _dzien and "#5a6d80" or "#8fa0b0"   -- drugi plan

    -- ============ PRZELACZNIK: druga scena (dawna STACJA POGODY 2) ============
    -- na dole, strzalka jak dawny chip; tap przelacza widocznosc drugiej sceny
    local _strzalka = sc:group{
        x = 292, y = 468, press = 0.9,
        tap = { action = "toggle_pogoda", label = "Pokaz/ukryj druga pogode", area = { -22, -22, 44, 44 } },
    }
    _strzalka:ellipse{ rx = 18, fill = _dzien and "#e8f2fb" or "#1f2b36" }
    local _grot = _strzalka:group{ rotate = Draw.bind("open", { range = { 0, 1 }, to = { 0, 180 }, tween = 200 }) }
    _grot:path{ d = "M-7 -3 L0 4 L7 -3", stroke = T3, sw = 2.4, cap = "round" }

    -- ============ TYTUL (wysrodkowany na gorze) ============

    -- ============ GORA: TEMPERATURA (lewa) i CISNIENIE (prawa) ============
    sc:text{ text = "TEMP C", x = 12, y = 71, size = 14, weight = 700, align = "left", fill = T2, maxW = 200 }
    sc:text{ text = Draw.bind("temp", { format = "%.1f °C" }), x = 12, y = 105, size = 30, weight = 700, align = "left", fill = T1, maxW = 200 }

    sc:text{ text = "CIŚNIENIE", x = 571, y = 71, size = 14, weight = 700, align = "right", fill = T2, maxW = 200 }
    sc:text{ text = Draw.bind("cis", { format = "%.1f hPa" }), x = 571, y = 105, size = 30, weight = 700, align = "right", fill = T1, maxW = 220 }

    -- ============ WIATR (lewy, pod wstega) ============
    sc:text{ text = "PRĘDKOŚĆ WIATRU", x = 12, y = 266, size = 14, weight = 700, align = "left", fill = T2, maxW = 220 }
    sc:text{ text = Draw.bind("wiatr", { format = "%.1f m/s" }), x = 12, y = 294, size = 28, weight = 700, align = "left", fill = T1, maxW = 200 }
    sc:text{ text = Draw.bind("podmuch", { format = "PODMUCH: %.1f m/s" }), x = 12, y = 326, size = 14, weight = 700, align = "left", fill = T3, maxW = 220 }

    -- ============ OPADY (prawy, pod wstega) ============
    sc:text{ text = "OPADY DESZCZU", x = 571, y = 256, size = 14, weight = 700, align = "right", fill = T2, maxW = 220 }
    sc:text{ text = Draw.bind("deszcz", { format = "%.1f mm/h" }), x = 571, y = 284, size = 28, weight = 700, align = "right", fill = T1, maxW = 200 }
    sc:text{ text = Draw.bind("deszczDzien", { format = "DZIEŃ: %.2f mm" }), x = 571, y = 316, size = 14, weight = 700, align = "right", fill = T3, maxW = 250 }

    -- ============ KIERUNEK WIATRU: pod roza wiatru ============
    sc:text{ text = Draw.bind("kier", { format = "%d°" }), x = 286, y = 350, size = 15, weight = 700, align = "right", fill = T4, maxW = 160 }
    sc:text{ text = Draw.bind("kierNazwa", { format = "%s" }), x = 292, y = 350, size = 15, weight = 700, align = "left", fill = T4, maxW = 100 }

    -- ============ DOL: WILGOTNOSC / SOLAR / UVI ============
    sc:text{ text = "WILGOTNOŚĆ", x = 97, y = 374, size = 13, weight = 700, align = "center", fill = T2, maxW = 160 }
    sc:text{ text = Draw.bind("wilg", { format = "%.0f%%" }), x = 97, y = 394, size = 24, weight = 700, align = "center", fill = T1, maxW = 160 }

    sc:text{ text = "SOLAR", x = 292, y = 374, size = 13, weight = 700, align = "center", fill = T2, maxW = 160 }
    sc:text{ text = Draw.bind("solar", { format = "%.0f lx" }), x = 292, y = 394, size = 24, weight = 700, align = "center", fill = T1, maxW = 200 }

    sc:text{ text = "UVI", x = 487, y = 374, size = 13, weight = 700, align = "center", fill = T2, maxW = 160 }
    sc:text{ text = Draw.bind("uv", { format = "%.1f" }), x = 487, y = 394, size = 24, weight = 700, align = "center", fill = T1, maxW = 160 }

    -- ============ STOPKA: aktualizacja ============
    sc:text{ text = Draw.bind("aktualizacja", { format = "Aktualizacja: %s" }), x = 292, y = 430, size = 13, weight = 700, align = "center", fill = T4, maxW = 480 }
end, {
    values = function()
        local temp = nval("LOKALNIE_TEMPERATURA")
        local wilg = nval("LOKALNIE_WILGOTNOSC")
        local wiatr = nval("LOKALNIE_PREDKOSC_WIATRU") or 0
        local podmuch = nval("LOKALNIE_PODMUCH_WIATRU") or 0
        local kier = nval("LOKALNIE_KIERUNEK_WIATRU") or 0
        local deszcz = nval("LOKALNIE_DESZCZ_mm_h") or 0
        local deszczD = nval("LOKALNIE_DESZCZ_DZIEN") or 0
        local cis = nval("LOKALNIE_CISNIENIE") or 0
        local solar = nval("LOKALNIE_SOLAR_LX") or 0
        local uvi = nval("LOKALNIE_UVI")
        local akt = ""
        pcall(function() akt = tostring(Wire.variable("CLU521000483", "LOKALNIE_AKTUALIZACJA_CZAS")()) end)

        local uv = uvi
        if uv == nil or uv == 0 then uv = uviZlx(solar) end

        return {
            temp = temp or 0,
            wilg = wilg or 0,
            wiatr = wiatr,
            podmuch = podmuch,
            kier = kier,
            kierNazwa = kierunekNazwa(kier),
            deszcz = deszcz,
            deszczDzien = deszczD,
            cis = cis,
            solar = solar,
            uv = uv,
            aktualizacja = akt,
            open = _pogoda_show.raw(),
        }
    end,
    actions = {
        toggle_pogoda = function() _pogoda_show.toggle() end,
    },
})

s:section("", "", { visible = function() return _pogoda_show.open() end })

s:scene("pogoda", "", function(sc)
    sc:size(440, 470)

    -- ============ TAPETA (jasna / ciemna) ============
    sc:image{ href = _dzien and "media:pogoda2_tlo_jasne" or "media:pogoda2_tlo", x = 0, y = 0, w = 440, h = 470 }

    -- ============ KOLORY (zalezne od pory dnia) ============
    local T1 = _dzien and "#1b2430" or "#ffffff"   -- wartosci glowne
    local T2 = _dzien and "#4a5a6e" or "#9aa4b0"   -- etykiety
    local T3 = _dzien and "#1f6f8f" or "#7fb6d9"   -- akcenty
    local T4 = _dzien and "#5b6b7d" or "#8a94a2"   -- drugi plan
    local C_TERMO = _dzien and "#c27f22" or "#e8a94f"
    local C_FAN   = _dzien and "#2f6fa8" or "#7fb6d9"
    local C_DROP3 = _dzien and "#1f8f7c" or "#6fc9b5"
    local C_PYLON = _dzien and "#4b55a8" or "#8f9ec4"
    local C_DROP5 = _dzien and "#2f6fa8" or "#7fb6d9"
    local C_SUN   = _dzien and "#c9a12a" or "#e8c84f"
    local C_UVB1  = _dzien and "#3a7a4f" or "#3a7a4f"
    local C_UVB2  = _dzien and "#c9a12a" or "#e8c84f"
    local C_UVB3  = _dzien and "#c04a3a" or "#d94f3f"

    -- ============ KAFEL 1: TEMPERATURA (x 8..216, y 8..156) ============
    sc:text{ text = "TEMPERATURA", x = 24, y = 32, size = 12, weight = 700, align = "left", fill = C_TERMO }
    sc:text{ text = Draw.bind("temp", { format = "%.1f" }), x = 24, y = 104, size = 44, weight = 700, align = "left", fill = T1 }
    sc:text{ text = "°C", x = 132, y = 112, size = 22, weight = 700, align = "left", fill = C_TERMO }
    sc:text{ text = Draw.bind("sensacja", { format = "Odczuwalna %.1f °C" }), x = 24, y = 130, size = 12, weight = 700, align = "left", fill = T2 }
    sc:text{ text = Draw.bind("wilg", { format = "Wilgotność %.0f%%" }), x = 24, y = 148, size = 12, weight = 700, align = "left", fill = T2 }

    -- ============ KAFEL 2: WIATR (x 224..432, y 8..156) ============
    sc:text{ text = "WIATR", x = 240, y = 32, size = 12, weight = 700, align = "left", fill = T3 }
    sc:text{ text = Draw.bind("wiatr", { format = "%.0f" }), x = 240, y = 104, size = 40, weight = 700, align = "left", fill = T1 }
    sc:text{ text = "m/s", x = 276, y = 112, size = 18, weight = 700, align = "left", fill = T3 }
    sc:text{ text = "PRĘDKOŚĆ", x = 240, y = 128, size = 10, weight = 700, align = "left", fill = T4 }
    sc:text{ text = Draw.bind("podmuch", { format = "PODMUCH %.1f m/s" }), x = 240, y = 146, size = 10, weight = 700, align = "left", fill = T2 }

    -- roza wiatru jest w tapiecie — igly nie rysujemy (powielala sie)
    sc:text{ text = Draw.bind("kier", { format = "%d°" }), x = 378, y = 124, size = 10, weight = 700, align = "center", fill = T2 }
    sc:text{ text = Draw.bind("kierNazwa", { format = "%s" }), x = 378, y = 142, size = 12, weight = 700, align = "center", fill = T3 }

    -- ============ KAFEL 3: OPADY DESZCZU (x 8..216, y 164..294) ============
    sc:text{ text = "OPADY DESZCZU", x = 24, y = 186, size = 12, weight = 700, align = "left", fill = C_DROP3 }
    sc:text{ text = Draw.bind("deszczDzien", { format = "DZIEŃ: %.2f mm" }), x = 32, y = 236, size = 10, weight = 700, align = "left", fill = _dzien and "#1f7a6a" or "#a8dccf" }
    sc:text{ text = Draw.bind("deszcz", { format = "%.1f" }), x = 24, y = 274, size = 30, weight = 700, align = "left", fill = T1 }
    sc:text{ text = "mm/h", x = 86, y = 280, size = 15, weight = 700, align = "left", fill = C_DROP3 }
    sc:text{ text = "AKTUALNIE", x = 140, y = 280, size = 10, weight = 700, align = "left", fill = T4 }
    -- 10 slupkow: historia opadu (0-5 mm) — wysokosc i kolor z wiazania
    local slupki = sc:group{ x = 132, y = 196 }
    for i = 0, 9 do
        local k = "d" .. tostring(i)
        slupki:rect{ x = i * 8, y = 0, w = 5, h = Draw.bind(k, { range = { 0, 5 }, to = { 3, 24 } }), r = 1.5,
            fill = Draw.bind(k, { range = { 0, 5 }, colors = { _dzien and "#9fc4c4" or "#2f6270", _dzien and "#3f9e9a" or "#6fc9b5" } }) }
    end

    -- ============ KAFEL 4: CISNIENIE (x 224..432, y 164..294) ============
    sc:text{ text = "CIŚNIENIE", x = 240, y = 186, size = 12, weight = 700, align = "left", fill = C_PYLON }
    sc:text{ text = Draw.bind("cis", { format = "%.1f" }), x = 240, y = 246, size = 28, weight = 700, align = "left", fill = T1 }
    sc:text{ text = "hPa", x = 240, y = 270, size = 13, weight = 700, align = "left", fill = _dzien and "#6a76c0" or "#aab8dd" }
    sc:text{ text = Draw.bind("cisOpis", { format = "%s" }), x = 240, y = 288, size = 11, weight = 700, align = "left", fill = _dzien and "#4b55a8" or "#6a7fa8" }
    -- luk cisnienia jest w tapiecie — wskazowki nie rysujemy (powielala sie)

    -- ============ KAFEL 5: WILGOTNOSC (x 8..216, y 302..432) ============
    sc:text{ text = "WILGOTNOŚĆ", x = 24, y = 324, size = 12, weight = 700, align = "left", fill = T3 }
    sc:text{ text = Draw.bind("wilg", { format = "%.0f" }), x = 24, y = 388, size = 40, weight = 700, align = "left", fill = T1 }
    sc:text{ text = "%", x = 92, y = 396, size = 20, weight = 700, align = "left", fill = T3 }
    sc:text{ text = Draw.bind("wilgOpis", { format = "%s" }), x = 34, y = 418, size = 11, weight = 700, align = "left", fill = _dzien and "#1f7a6a" or "#a8dccf" }

    -- ============ KAFEL 6: NASLONECZNIENIE I UV (x 224..432, y 302..432) ============
    sc:text{ text = "NASŁONECZNIENIE I UV", x = 240, y = 324, size = 12, weight = 700, align = "left", fill = _dzien and "#8a5fb0" or "#c9a0d9" }
    sc:text{ text = "SOLAR", x = 240, y = 372, size = 10, weight = 700, align = "left", fill = T4 }
    sc:text{ text = Draw.bind("solar", { format = "%.2f lx" }), x = 240, y = 390, size = 15, weight = 700, align = "left", fill = T1 }
    sc:text{ text = "UVI", x = 352, y = 372, size = 10, weight = 700, align = "left", fill = T4 }
    sc:text{ text = Draw.bind("uv", { format = "%.1f" }), x = 352, y = 390, size = 15, weight = 700, align = "left", fill = T1 }
    sc:text{ text = Draw.bind("uvOpis", { format = "%s" }), x = 240, y = 412, size = 11, weight = 700, align = "left", fill = T2 }
    sc:rect{ x = 242, y = 431, w = Draw.bind("uv", { range = { 0, 12 }, to = { 0, 166 } }), h = 4, r = 2,
        fill = Draw.bind("uv", { range = { 0, 12 }, colors = { C_UVB1, C_UVB2, C_UVB3 } }) }

    -- ============ STOPKA ============
    sc:text{ text = "Online", x = 34, y = 453, size = 11, weight = 700, align = "left", fill = _dzien and "#1f8a4a" or "#7fd9a0" }
    sc:text{ text = Draw.bind("aktualizacja", { format = "Aktualizacja: %s" }), x = 96, y = 453, size = 10, weight = 700, align = "left", fill = T2 }
end, {
    values = function()
        local temp = nval("LOKALNIE_TEMPERATURA")
        local wilg = nval("LOKALNIE_WILGOTNOSC")
        local wiatr = nval("LOKALNIE_PREDKOSC_WIATRU") or 0
        local podmuch = nval("LOKALNIE_PODMUCH_WIATRU") or 0
        local kier = nval("LOKALNIE_KIERUNEK_WIATRU") or 0
        local deszcz = nval("LOKALNIE_DESZCZ_mm_h") or 0
        local deszczD = nval("LOKALNIE_DESZCZ_DZIEN") or 0
        local cis = nval("LOKALNIE_CISNIENIE") or 0
        local solar = nval("LOKALNIE_SOLAR_LX") or 0
        local uvi = nval("LOKALNIE_UVI")
        local akt = strval("LOKALNIE_AKTUALIZACJA_CZAS")

        -- odczuwalna: lekka korekta wilgotnoscia (wilg 50% = brak korekty)
        local sensacja = nil
        if temp ~= nil and wilg ~= nil then
            sensacja = temp - ((wilg - 50) * 0.03)
        elseif temp ~= nil then
            sensacja = temp
        end

        local uv = uvi
        if uv == nil or uv == 0 then uv = uviZlx(solar) end

        -- kat wskazowki cisnienia: 980 hPa -> -120 deg, 1040 -> +120 deg
        local cisKat = ((cis - 980) / 60) * 240 - 120
        if cisKat < -120 then cisKat = -120 end
        if cisKat > 120 then cisKat = 120 end

        local out = {
            temp = temp or 0,
            sensacja = sensacja or 0,
            wilg = wilg or 0,
            wiatr = wiatr,
            podmuch = podmuch,
            kier = kier,
            kierNazwa = kierunekNazwa(kier),
            deszcz = deszcz,
            deszczDzien = deszczD,
            cis = cis,
            cisOpis = opisCis(cis),
            cisKat = cisKat,
            solar = solar,
            uv = uv,
            uvOpis = opisUV(uv),
            wilgOpis = opisWilg(wilg),
            rosy = punktRosy(temp, wilg) or 0,
            aktualizacja = akt,
        }
        for i = 0, 9 do out["d" .. tostring(i)] = deszcz end
        return out
    end,
})

end)
