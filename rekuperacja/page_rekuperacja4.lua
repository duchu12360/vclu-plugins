-- Dashboard REKUPERACJA 4 — tapeta bez wartości (715x675) + dane z rekuperatora + animacje.
-- Wszystkie wartości i etykiety są tekstami sceny (tapeta ich nie zawiera).

-- stan rozwinietej diagnostyki (0 = zwiniety, 1 = rozwiniety), trzymany miedzy reloadami
-- Motyw wg pory dnia: jasny 6:00-18:00, ciemny 18:00-6:00 (vCLU przelicza co minute)
local _godzina = (function()
    local ok, h = pcall(function() return os.date("*t").hour end)
    if ok and type(h) == "number" then return h end
    return 12
end)()
local _jasnosc_mod = require("jasnosc")
local function _motyw(d)
    return {
        accent = d and "#1FA88E" or "#27C2A8",
        background = d and "#F2F5F8" or "#141A21",
        cardBg = d and "#FFFFFF" or "#1B2430",
        text = d and "#141A21" or "#E6EDF3",
    }
end

local reku4_diag = VirtualNumber:new("REKU4_DIAG", { initial = 0, persist = true })

local function val(path)
    local o = _:get(path)
    if not o then return nil end
    if o.getValue then return o:getValue() end
    if o.get then return o:get() end
    return nil
end

Dashboard.dynamic("rekuperacja_4", function(s)
    local _dzien = _jasnosc_mod.dzien()
    s:name("REKUPERACJA")
    s:auth("session")
    s:remote()
    s:theme(_motyw(_dzien))
    s:tabGroup("ŁUKASZ_finał")
    s:section("")

s:scene("centrala4", "", function(sc)
    sc:size(715, 800)

    -- ============ TLO ============
    -- kolory zalezne od pory dnia (dzien = jasna tapeta, noc = ciemna)
    local T1 = _dzien and "#0f1b2d" or "#ffffff"   -- wartosci glowne
    local T2 = _dzien and "#3f5266" or "#c7d4e0"   -- etykiety
    local T3 = _dzien and "#1a7a86" or "#5fe3c9"   -- akcenty
    local T4 = _dzien and "#5a6d80" or "#8fa0b0"   -- drugi plan
    local LINIA = _dzien and "#9fb8bd" or "#1d6f72"
    local PILL_TLO = _dzien and "#eaf1f5" or "#131c2c"
    local PILL_TLO_ON = _dzien and "#d6ece7" or "#12303a"
    local PILL_OBR = _dzien and "#b6c6d3" or "#3b4d63"
    local DIAG_TLO = _dzien and "#eaf1f5" or "#16233a"
    local IKONA_OFF = _dzien and "#5a6d80" or "#9fb3c8"
    local PILL_TEKST = _dzien and "#141A21" or "#dbe6f0"

    -- tlo: dzien = jasne pod cala scena, noc = ciemne
    sc:rect{ x = 0, y = 0, w = 715, h = 1510, fill = _dzien and "#f2f5f8" or "#0b1120" }
    sc:image{ href = _dzien and "media:rekuperacja4_tlo_jasne" or "media:rekuperacja4_tlo", x = 0, y = 40, w = 715, h = 675 }

    -- ============ ETYKIETY ============
    sc:text{ text = "CZERPNIA", x = 62, y = 172, size = 20, weight = 700, align = "center", fill = T2, maxW = 160 }
    sc:text{ text = "WYRZUTNIA", x = 653, y = 172, size = 20, weight = 700, align = "center", fill = T2, maxW = 160 }
    sc:text{ text = "WYCIĄG", x = 62, y = 388, size = 20, weight = 700, align = "center", fill = T2, maxW = 160 }
    sc:text{ text = "NAWIEW", x = 668, y = 388, size = 20, weight = 700, align = "center", fill = T2, maxW = 160 }

    -- ============ WARTOŚCI ============
    -- temperatury: górny rząd (czerpnia/wyrzutnia), dolny (wyciąg/nawiew)
    sc:text{ text = Draw.bind("t_czerpnia", { format = "%.1f °C" }), x = 62, y = 226, size = 26, weight = 700, align = "center", fill = T1, maxW = 180 }
    sc:text{ text = Draw.bind("t_wyrzutnia", { format = "%.1f °C" }), x = 668, y = 226, size = 26, weight = 700, align = "center", fill = T1, maxW = 180 }
    sc:text{ text = Draw.bind("t_wyciag", { format = "%.1f °C" }), x = 62, y = 418, size = 26, weight = 700, align = "center", fill = T1, maxW = 180 }
    sc:text{ text = Draw.bind("t_nawiew", { format = "%.1f °C" }), x = 668, y = 418, size = 26, weight = 700, align = "center", fill = T1, maxW = 180 }

    -- przepływy: pod wstęgami
    sc:text{ text = Draw.bind("przeplyw", { format = "%d%%" }), x = 62, y = 458, size = 22, weight = 700, align = "center", fill = "#ffd166", maxW = 120 }
    sc:text{ text = Draw.bind("wywiew", { format = "%d%%" }), x = 653, y = 458, size = 22, weight = 700, align = "center", fill = T3, maxW = 120 }

    -- tryb pracy pod rombem
    -- linie po bokach trybu pracy
    sc:rect{ x = 40, y = 501, w = 196, h = 1, fill = LINIA, opacity = 0.9 }
    sc:rect{ x = 486, y = 501, w = 196, h = 1, fill = LINIA, opacity = 0.9 }
    sc:text{ text = Draw.bind("tryb_pracy", { format = "%s" }), x = 361, y = 502, size = 20, weight = 700, align = "center", fill = T3, maxW = 280 }

    -- WILGOTNOŚĆ / ODZYSK CIEPŁA / FILTR — pod domem
    sc:text{ text = "WILGOTNOŚĆ", x = 120, y = 548, size = 20, weight = 700, align = "center", fill = T4, maxW = 200 }
    sc:text{ text = Draw.bind("wilgotnosc", { format = "%d%%" }), x = 120, y = 584, size = 34, weight = 700, align = "center", fill = T1, maxW = 160 }

    sc:text{ text = "ODZYSK CIEPŁA", x = 357, y = 548, size = 20, weight = 700, align = "center", fill = T4, maxW = 240 }
    sc:text{ text = Draw.bind("odzysk", { format = "%.0f%%" }), x = 357, y = 584, size = 34, weight = 700, align = "center", fill = T1, maxW = 160 }

    sc:text{ text = "FILTR", x = 594, y = 548, size = 20, weight = 700, align = "center", fill = T4, maxW = 200 }
    sc:text{ text = Draw.bind("filtr", { format = "%d%%" }), x = 594, y = 584, size = 34, weight = 700, align = "center", fill = T1, maxW = 160 }

    -- ============ ANIMACJE ============
    -- pulsujący obrys rombu (wymiennik) — romb srodek (361,257), przekątne 54x50
    local puls = sc:group{ x = 361, y = 297, behave = { type = "pulse", period = 2.4, scale = { 0.96, 1.04 }, opacity = { 0.35, 0.9 } } }
    puls:path{ d = "M0 -50 L54 0 L0 50 L-54 0 Z", stroke = T3, sw = 2, opacity = 0.35 }

    -- przepływające kreski po wstęgach (animacja flow)
    -- niebieska: lewy górny do rombu; czerwona: romb na prawo
    sc:path{ d = "M0 241 H230 L361 297", stroke = "#5cc8ff", sw = 5, cap = "round", opacity = 0.9,
        flow = { speed = { bind = "przeplyw", range = { 0, 100 }, to = { 0, 55 }, tween = 1200 }, dash = { 2, 14 } } }
    sc:path{ d = "M361 297 L490 241 H715", stroke = "#ff6b7a", sw = 5, cap = "round", opacity = 0.9,
        flow = { speed = { bind = "wywiew", range = { 0, 100 }, to = { 0, 55 }, tween = 1200 }, dash = { 2, 14 } } }
    -- pomarańczowa: lewy dolny do rombu; turkusowa: romb na prawo
    sc:path{ d = "M0 353 H210 L361 297", stroke = "#ffd166", sw = 5, cap = "round", opacity = 0.9,
        flow = { speed = { bind = "wywiew", range = { 0, 100 }, to = { 0, 55 }, tween = 1200 }, dash = { 2, 14 } } }
    sc:path{ d = "M361 297 L470 353 H715", stroke = T3, sw = 5, cap = "round", opacity = 0.9,
        flow = { speed = { bind = "przeplyw", range = { 0, 100 }, to = { 0, 55 }, tween = 1200 }, dash = { 2, 14 } } }

    -- ================= PRZYCISKI (tap) =================
    -- wspolny styl przyciskow (pill + ikona + poswiata)
    local function pill(g, w, h, bindKey, kolor, etykieta, ikona, odsun, sz)
        g:rect{ x = -w/2, y = -h/2, w = w, h = h, r = h/2,
            fill = Draw.bind(bindKey, { map = { ["1"] = PILL_TLO_ON, ["0"] = PILL_TLO } }),
            stroke = Draw.bind(bindKey, { map = { ["1"] = kolor, ["0"] = PILL_OBR } }),
            sw = Draw.bind(bindKey, { map = { ["1"] = 3, ["0"] = 2 } }) }

        -- ikona: osobna grupa przesunieta w lewo, zeby nie nachodzila na napis
        local kolorIk = Draw.bind(bindKey, { map = { ["1"] = kolor, ["0"] = IKONA_OFF } })
        local ik = g:group{ x = -(w/2) + 42, y = 0 }
        if ikona == "power" then
            ik:path{ d = "M0 -15 V0", stroke = kolorIk, sw = 4, cap = "round" }
            ik:path{ d = "M-10 -9 A14 14 0 1 0 10 -9", stroke = kolorIk, sw = 4, cap = "round" }
        elseif ikona == "leaf" then
            ik:path{ d = "M-12 11 C-12 -5 0 -14 14 -14 C14 1 5 11 -9 11 Z", stroke = kolorIk, sw = 4, cap = "round" }
            ik:path{ d = "M-13 15 L5 -4", stroke = kolorIk, sw = 4, cap = "round" }
        elseif ikona == "gauge" then
            ik:path{ d = "M-14 9 A14 14 0 1 1 14 9", stroke = kolorIk, sw = 4, cap = "round" }
            ik:path{ d = "M0 5 L9 -8", stroke = kolorIk, sw = 4, cap = "round" }
            ik:ellipse{ cx = 0, cy = 5, rx = 4, ry = 4, fill = kolorIk }
        end

        g:text{ text = etykieta, x = odsun or 0, y = 0, size = sz or 24, weight = 700,
            fill = Draw.bind(bindKey, { map = { ["1"] = T1, ["0"] = PILL_TEKST } }), align = "center" }
    end

    -- ON / OFF w gornych rogach
    local on = sc:group{ x = 100, y = 36, press = 0.94,
        tap = { action = "on", label = "Wlacz rekuperacje", area = { -80, -26, 160, 52 } } }
    pill(on, 160, 52, "on", "#1f8a5c", "ON", "power", 14, 22)

    local off = sc:group{ x = 615, y = 36, press = 0.94,
        tap = { action = "off", label = "Wylacz rekuperacje", area = { -80, -26, 160, 52 } } }
    pill(off, 160, 52, "wyl", "#a84a4a", "OFF", "power", 14, 22)

    -- NORMALNY / TURBO pod domem
    local norm = sc:group{ x = 180, y = 666, press = 0.94,
        tap = { action = "normal", label = "Tryb normalny", area = { -130, -32, 260, 64 } } }
    pill(norm, 260, 64, "normalny", "#1f8a5c", "NORMALNY", "leaf", 18, 24)

    local turbo = sc:group{ x = 535, y = 666, press = 0.94,
        tap = { action = "turbo", label = "Tryb turbo", area = { -130, -32, 260, 64 } } }
    pill(turbo, 260, 64, "turbo", "#2f6f9e", "TURBO", "gauge", 18, 24)

    -- DIAGNOSTYKA nad stopka aktualizacji
    local diagBtn = sc:group{ x = 357, y = 756, press = 0.94,
        tap = { action = "diag", label = "Diagnostyka", area = { -220, -32, 440, 64 } } }
    diagBtn:rect{ x = -220, y = -32, w = 440, h = 64, r = 32, fill = DIAG_TLO, stroke = PILL_OBR, sw = 2 }

    -- kolo zebate (obwodka) w osobnej grupie po lewej
    local gear = diagBtn:group{ x = -168, y = 0 }
    gear:path{ d = "M14.7 -2.9 L19.8 -2.5 L19.8 2.5 L14.7 2.9 L12.5 8.3 L15.8 12.3 L12.3 15.8 L8.3 12.5 L2.9 14.7 L2.5 19.8 L-2.5 19.8 L-2.9 14.7 L-8.3 12.5 L-12.3 15.8 L-15.8 12.3 L-12.5 8.3 L-14.7 2.9 L-19.8 2.5 L-19.8 -2.5 L-14.7 -2.9 L-12.5 -8.3 L-15.8 -12.3 L-12.3 -15.8 L-8.3 -12.5 L-2.9 -14.7 L-2.5 -19.8 L2.5 -19.8 L2.9 -14.7 L8.3 -12.5 L12.3 -15.8 L15.8 -12.3 L12.5 -8.3 Z", stroke = IKONA_OFF, sw = 3.2 }
    gear:ellipse{ cx = 0, cy = 0, rx = 7, ry = 7, stroke = IKONA_OFF, sw = 3.2 }

    diagBtn:text{ text = "DIAGNOSTYKA", x = 6, y = 0, size = 24, weight = 700, fill = PILL_TEKST, align = "center" }
    diagBtn:text{ text = Draw.bind("diag", { map = { ["1"] = "▲", ["0"] = "▼" } }), x = 168, y = 0, size = 20, weight = 700, fill = T4 }

end, {
    values = function()
        local czerpnia = val("CLU501000171.MOD6905") or 0
        local wyciag = val("CLU501000171.MOD8223") or 0
        local nawiew = val("CLU501000171.MOD1571") or 0
        local przeplyw = val("CLU501000171.MOD5578") or 0
        local wywiew = val("CLU501000171.MOD5215") or 0
        local wilg = val("CLU501000171.MOD2232") or 0
        local filtr = val("CLU501000171.MOD3076") or 0
        local tryb = val("CLU501000171.MOD6483") or 2

        local odzysk = 0
        local roznica = wyciag - czerpnia
        if roznica > 0.5 then
            odzysk = (nawiew - czerpnia) / roznica * 100
            if odzysk < 0 then odzysk = 0 end
            if odzysk > 100 then odzysk = 100 end
        end

        local wyrzutnia = wyciag - (nawiew - czerpnia)
        if wyrzutnia < czerpnia then wyrzutnia = czerpnia end

        local wlaczona = 0
        if przeplyw > 0 then wlaczona = 1 end

        local trybPracy = ""
        pcall(function()
            local v = Wire.variable("CLU501000171", "TRYB_PRACY")()
            if v ~= nil then trybPracy = tostring(v) end
        end)

        local akt = ""
        pcall(function()
            akt = tostring(Wire.variable("CLU501000171", "INFORMACJE_REKUPERACJA3")() or "")
        end)
        if akt == "" then
            pcall(function()
                akt = tostring(Wire.variable("CLU501000171", "INFORMACJE_REKUPERACJA")() or "")
            end)
        end

        return {
            t_czerpnia = czerpnia,
            t_wyciag = wyciag,
            t_nawiew = nawiew,
            t_wyrzutnia = wyrzutnia,
            przeplyw = przeplyw,
            wywiew = wywiew,
            odzysk = odzysk,
            wilgotnosc = wilg,
            filtr = filtr,
            tryb_pracy = trybPracy,
            aktualizacja = akt,
            on = wlaczona,
            wyl = 1 - wlaczona,
            turbo = (tryb == 4) and 1 or 0,
            normalny = (tryb == 4) and 0 or 1,
            obr_went = przeplyw * 3.6,
            wilg_sypialnia = val("CLU501000171.DIAGNOSTYKA_WILGOTNOSC_REKU") or 0,
            wilg_podworko = val("CLU501000171.DIAGNOSTYKA_WILGOTNOSC_ZEWN") or 0,
            wilg_lazienka = val("CLU501000171.DIAGNOSTYKA_WILGOTNOSC_LAZIENKA") or 0,
            wilg_schody = val("CLU501000171.DIAGNOSTYKA_WILGOTNOSC_KLATKA") or 0,
            temp_sypialnia = val("CLU501000171.DIAGNOSTYKA_TEMP_DOM") or 0,
            temp_podworko = val("CLU501000171.DIAGNOSTYKA_TEMP_ZEWN_SUROWA_UJEMNA") or 0,
            temp_lazienka = val("CLU501000171.DIAGNOSTYKA_TEMP_LAZIENKA") or 0,
            temp_schody = val("CLU501000171.DIAGNOSTYKA_TEMP_KLATKA") or 0,
            rosy_dom = (Wire.variable("CLU501000171", "DIAGNOSTYKA_PUNKT_ROSY_DOM")() or 0),
            rosy_podworko = (Wire.variable("CLU501000171", "DIAGNOSTYKA_PUNKT_ROSY_ZEWN")() or 0),
            temp_panel = val("CLU752163.PAN7090") or 0,
            temp_gabinet = (function()
                local s2 = tostring(Wire.variable("CLU521000483", "TEMPERATURA_DOM")() or "")
                local n = tonumber(string.match(s2, "%-?[%d%.]+") or "")
                return n or 0
            end)(),
            info1 = val("CLU501000171.INFORMACJE_REKUPERACJA3") or "",
            info2 = val("CLU501000171.INFORMACJE_REKUPERACJA") or "",
            info3 = val("CLU501000171.INFORMACJE_REKUPERACJA2") or "",
            diag = (function()
                local v = reku4_diag:getValue()
                if v and v > 0.5 then return 1 end
                return 0
            end)(),
        }
    end,
    actions = {
        diag = function()
            local v = reku4_diag:getValue() or 0
            if v > 0.5 then reku4_diag:setValue(0) else reku4_diag:setValue(1) end
        end,
        on = function() _:get("CLU501000171.MOD3697"):setValue(2) end,
        off = function() _:get("CLU501000171.MOD3697"):setValue(0) end,
        normal = function() _:get("CLU501000171.MOD6483"):setValue(2) end,
        turbo = function() _:get("CLU501000171.MOD6483"):setValue(4) end,
    },
})

-- ================= DRUGA SEKCJA: DIAGNOSTYKA (rozwijana po kliknieciu) =================
s:section("", "", { visible = function()
    local v = reku4_diag:getValue() or 0
    return v > 0.5
end })

s:scene("diagnostyka", "", function(sc)
    sc:size(715, 760)

    local T1 = _dzien and "#0f1b2d" or "#ffffff"
    local T2 = _dzien and "#3f5266" or "#c7d4e0"
    local T3 = _dzien and "#1a7a86" or "#7fb6d9"
    local T4 = _dzien and "#5a6d80" or "#8fa0b0"

    -- WILGOTNOSC
    sc:text{ weight = 700, text = Draw.bind("tryb_pracy"), x = 357, y = 24, size = 24, fill = T2, align = "center", maxW = 700 }
    sc:text{ weight = 700, text = "WILGOTNOŚĆ", x = 357, y = 66, size = 22, fill = T4, align = "center", maxW = 700 }
    sc:text{ text = Draw.bind("wilg_podworko", { format = "%d%%" }), x = 100, y = 111, size = 34, weight = 700, fill = T1, align = "center", maxW = 160 }
    sc:text{ weight = 700, text = "PODWÓRKO", x = 100, y = 144, size = 21, fill = T4, align = "center", maxW = 160 }
    sc:text{ text = Draw.bind("wilg_lazienka", { format = "%d%%" }), x = 271, y = 111, size = 34, weight = 700, fill = T1, align = "center", maxW = 160 }
    sc:text{ weight = 700, text = "ŁAZIENKA", x = 271, y = 144, size = 21, fill = T4, align = "center", maxW = 160 }
    sc:text{ text = Draw.bind("wilg_schody", { format = "%d%%" }), x = 442, y = 111, size = 34, weight = 700, fill = T1, align = "center", maxW = 160 }
    sc:text{ weight = 700, text = "SCHODY", x = 442, y = 144, size = 21, fill = T4, align = "center", maxW = 160 }
    sc:text{ text = Draw.bind("wilg_sypialnia", { format = "%d%%" }), x = 613, y = 111, size = 34, weight = 700, fill = T1, align = "center", maxW = 160 }
    sc:text{ weight = 700, text = "SYPIALNIA", x = 613, y = 144, size = 21, fill = T4, align = "center", maxW = 160 }

    -- TEMPERATURA
    sc:text{ weight = 700, text = "TEMPERATURA", x = 357, y = 192, size = 22, fill = T4, align = "center", maxW = 700 }
    sc:text{ text = Draw.bind("temp_podworko", { format = "%.1f °C" }), x = 100, y = 237, size = 34, weight = 700, fill = T1, align = "center", maxW = 160 }
    sc:text{ weight = 700, text = "PODWÓRKO", x = 100, y = 270, size = 21, fill = T4, align = "center", maxW = 160 }
    sc:text{ text = Draw.bind("temp_lazienka", { format = "%.1f °C" }), x = 271, y = 237, size = 34, weight = 700, fill = T1, align = "center", maxW = 160 }
    sc:text{ weight = 700, text = "ŁAZIENKA", x = 271, y = 270, size = 21, fill = T4, align = "center", maxW = 160 }
    sc:text{ text = Draw.bind("temp_schody", { format = "%.1f °C" }), x = 442, y = 237, size = 34, weight = 700, fill = T1, align = "center", maxW = 160 }
    sc:text{ weight = 700, text = "SCHODY", x = 442, y = 270, size = 21, fill = T4, align = "center", maxW = 160 }
    sc:text{ text = Draw.bind("temp_sypialnia", { format = "%.1f °C" }), x = 613, y = 237, size = 34, weight = 700, fill = T1, align = "center", maxW = 160 }
    sc:text{ weight = 700, text = "SYPIALNIA", x = 613, y = 270, size = 21, fill = T4, align = "center", maxW = 160 }

    -- GABINET / SALON
    sc:text{ text = Draw.bind("temp_gabinet", { format = "%.1f °C" }), x = 271, y = 321, size = 34, weight = 700, fill = T1, align = "center", maxW = 160 }
    sc:text{ weight = 700, text = "GABINET", x = 271, y = 354, size = 21, fill = T4, align = "center", maxW = 160 }
    sc:text{ text = Draw.bind("temp_panel", { format = "%.1f °C" }), x = 442, y = 321, size = 34, weight = 700, fill = T1, align = "center", maxW = 160 }
    sc:text{ weight = 700, text = "SALON", x = 442, y = 354, size = 21, fill = T4, align = "center", maxW = 160 }

    -- PUNKT ROSY
    sc:text{ weight = 700, text = "PUNKT ROSY", x = 357, y = 402, size = 22, fill = T4, align = "center", maxW = 700 }
    sc:text{ text = Draw.bind("rosy_podworko", { format = "%.1f °C" }), x = 271, y = 447, size = 34, weight = 700, fill = T1, align = "center", maxW = 160 }
    sc:text{ weight = 700, text = "PODWÓRKO", x = 271, y = 480, size = 21, fill = T4, align = "center", maxW = 160 }
    sc:text{ text = Draw.bind("rosy_dom", { format = "%.1f °C" }), x = 442, y = 447, size = 34, weight = 700, fill = T1, align = "center", maxW = 160 }
    sc:text{ weight = 700, text = "DOM", x = 442, y = 480, size = 21, fill = T4, align = "center", maxW = 160 }

    -- INFORMACJE Z CENTRALI
    sc:text{ weight = 700, text = Draw.bind("info1"), x = 357, y = 540, size = 22, fill = T2, align = "center", maxW = 640 }
    sc:text{ weight = 700, text = Draw.bind("info2"), x = 357, y = 584, size = 22, fill = T2, align = "center", maxW = 640 }
    sc:text{ weight = 700, text = Draw.bind("info3"), x = 357, y = 628, size = 22, fill = T2, align = "center", maxW = 640 }

    -- AKTUALIZACJA
    sc:text{ text = Draw.bind("aktualizacja"), x = 357, y = 684, size = 18, fill = T4, align = "center", maxW = 640 }
end, {
    values = function()
        return {
            tryb_pracy = (function()
                local t = ""
                pcall(function() t = tostring(Wire.variable("CLU501000171", "TRYB_PRACY")() or "") end)
                return t
            end)(),
            wilg_podworko = val("CLU501000171.DIAGNOSTYKA_WILGOTNOSC_ZEWN") or 0,
            wilg_lazienka = val("CLU501000171.DIAGNOSTYKA_WILGOTNOSC_LAZIENKA") or 0,
            wilg_schody = val("CLU501000171.DIAGNOSTYKA_WILGOTNOSC_KLATKA") or 0,
            wilg_sypialnia = val("CLU501000171.DIAGNOSTYKA_WILGOTNOSC_REKU") or 0,
            temp_podworko = val("CLU501000171.DIAGNOSTYKA_TEMP_ZEWN_SUROWA_UJEMNA") or 0,
            temp_lazienka = val("CLU501000171.DIAGNOSTYKA_TEMP_LAZIENKA") or 0,
            temp_schody = val("CLU501000171.DIAGNOSTYKA_TEMP_KLATKA") or 0,
            temp_sypialnia = val("CLU501000171.DIAGNOSTYKA_TEMP_DOM") or 0,
            temp_gabinet = (function()
                local s2 = tostring(Wire.variable("CLU521000483", "TEMPERATURA_DOM")() or "")
                local n = tonumber(string.match(s2, "%-?[%d%.]+") or "")
                return n or 0
            end)(),
            temp_panel = val("CLU752163.PAN7090") or 0,
            rosy_podworko = (Wire.variable("CLU501000171", "DIAGNOSTYKA_PUNKT_ROSY_ZEWN")() or 0),
            rosy_dom = (Wire.variable("CLU501000171", "DIAGNOSTYKA_PUNKT_ROSY_DOM")() or 0),
            info1 = val("CLU501000171.INFORMACJE_REKUPERACJA3") or "",
            info2 = val("CLU501000171.INFORMACJE_REKUPERACJA") or "",
            info3 = val("CLU501000171.INFORMACJE_REKUPERACJA2") or "",
            aktualizacja = (function()
                local a = ""
                pcall(function() a = tostring(Wire.variable("CLU501000171", "INFORMACJE_REKUPERACJA3")() or "") end)
                if a == "" then pcall(function() a = tostring(Wire.variable("CLU501000171", "INFORMACJE_REKUPERACJA")() or "") end) end
                return a
            end)(),
        }
    end,
})

end)

