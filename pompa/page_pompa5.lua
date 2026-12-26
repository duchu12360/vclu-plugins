-- Dashboard POMPA 5 — pompa ciepla w ukladzie domu (scene widget).
-- Tapeta: pompa_tlo (noc) / pompa_tlo_jasne (dzien), 880x495.
-- Uklad jak w referencji: dane PRZY rysunku (nad pompa, przy wezu, przy zasobniku,
-- w gabinecie), a to czego nie ma przy rysunku — w pasku pod domem.
-- Dane: CLU521000483 (te same zmienne co zakladka POMPA).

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

-- wartosc liczbowa ze zmiennej (zmienne przychodza jako tekst, np. "24.8\u{00b0}C")
local function nval(name)
    local ok, v = pcall(function()
        return Wire.variable("CLU521000483", name)()
    end)
    if not ok or v == nil then return nil end
    if type(v) == "number" then return v end
    local t = tostring(v)
    local n = tonumber(t)
    if n then return n end
    -- wyciagnij pierwsza liczbe z tekstu (obsluga przecinka i minusa)
    local m = string.match(t, "-?%d+[%.,]?%d*")
    if not m then return nil end
    m = string.gsub(m, ",", ".")
    return tonumber(m)
end

-- wartosc liczbowa jako tekst bez jednostki (do %s) - z "24.8\u{00b0}C" robi "24.8"
local function tval(name)
    local n = nval(name)
    if n == nil then return "-" end
    local t = tostring(n)
    if string.find(t, "^%-0%.?0*$") then t = "0" end
    return t
end

-- wartosc tekstowa ze zmiennej
local function sval(name)
    local ok, v = pcall(function()
        return Wire.variable("CLU521000483", name)()
    end)
    if not ok or v == nil then return "" end
    return tostring(v)
end

Dashboard.dynamic("pompa_5", function(s)
    local _dzien = _jasnosc_mod.dzien()
    s:name("POMPA")
    s:auth("session")
    s:remote()
    s:theme(_motyw(_dzien))
    s:tabGroup("ŁUKASZ_finał")
    s:width("normal")
    s:columns(1)
    s:section("")

s:scene("pompa5", "", function(sc)
    sc:size(880, 1940)

    -- ============ PALETA (zalezna od pory dnia) ============
    local T1 = _dzien and "#0f1b2d" or "#ffffff"   -- wartosci glowne
    local T2 = _dzien and "#3f5266" or "#c7d4e0"   -- etykiety
    local T3 = _dzien and "#1a7a86" or "#5fe3c9"   -- akcenty
    local T4 = _dzien and "#5a6d80" or "#8fa0b0"   -- drugi plan
    local KARTA = _dzien and "#ffffff" or "#131c2c"
    local KARTA_OBR = _dzien and "#dbe4ec" or "#2b3d55"
    local TLO = _dzien and "#f1f5f8" or "#0a101c"
    local CZERW = _dzien and "#c9485a" or "#ff6b7a"
    local ZIEL = _dzien and "#1f8a5c" or "#3ee08f"
    local POM = _dzien and "#b8741a" or "#ffb347"
    local NIEB = _dzien and "#2f6f9e" or "#5cc8ff"

    -- ============ TLO ============
    sc:rect{ x = 0, y = 0, w = 880, h = 1940, fill = TLO }
    sc:image{ href = _dzien and "media:pompa_tlo_jasne" or "media:pompa_tlo", x = 0, y = 0, w = 880, h = 1940 }

    -- ============ GORNE PLAKIETKI (y 28..88) ============
    -- lewa: PRIORYTET, prawa: STAN PRACY
    sc:text{ text = Draw.bind("prio_badge", { format = "PRIORYTET: %s" }), x = 112, y = 58, size = 24, weight = 800, align = "center", fill = POM, maxW = 180 }
    sc:text{ text = Draw.bind("spr_stan"), x = 315, y = 58, size = 24, weight = 800, align = "center", fill = NIEB, maxW = 180 }

    -- ============ LEWA KOLUMNA: KARTY ============
    -- KARTA 1: JEDNOSTKA ZEWNETRZNA (y 122..397, x 22..407)
    sc:text{ text = "TEMP. ZEWN.", x = 32, y = 152, size = 17, weight = 800, align = "left", fill = T2, maxW = 170 }
    sc:text{ text = Draw.bind("zewn", { format = "%s °C" }), x = 32, y = 185, size = 30, weight = 800, align = "left", fill = T1, maxW = 170 }
    sc:text{ text = "ŚRED. TEMP. ZEWN.", x = 32, y = 330, size = 17, weight = 800, align = "left", fill = T2, maxW = 190 }
    sc:text{ text = Draw.bind("sred_zewn", { format = "%s °C" }), x = 32, y = 363, size = 30, weight = 800, align = "left", fill = T1, maxW = 170 }

    -- ============ POWROT / ZASILANIE: pod obrazkiem, przy strzalkach (400..596) ============
    -- ZASILANIE po lewej stronie strzalek (do prawej), POWROT po prawej (do lewej)
    sc:text{ text = "ZASILANIE", x = 150, y = 470, size = 17, weight = 800, align = "right", fill = T2, maxW = 150 }
    sc:text{ text = Draw.bind("zasil", { format = "%s °C" }), x = 150, y = 502, size = 26, weight = 800, align = "right", fill = CZERW, maxW = 150 }
    sc:text{ text = "POWRÓT", x = 300, y = 470, size = 17, weight = 800, align = "left", fill = T2, maxW = 150 }
    sc:text{ text = Draw.bind("powr", { format = "%s °C" }), x = 300, y = 502, size = 26, weight = 800, align = "left", fill = NIEB, maxW = 150 }

    -- KARTA 2: POMPA / INWERTER (y 600..874)

    -- KARTA 3: ZASOBNIK CWU (y 1075..1351)
    sc:text{ text = Draw.bind("cwu", { format = "%s °C" }), x = 280, y = 1303, size = 34, weight = 800, align = "left", fill = T1, maxW = 190 }

    -- KARTA 4: DOM (y 1542..1811)
    sc:text{ text = Draw.bind("gabin", { format = "%s °C" }), x = 60, y = 1580, size = 30, weight = 800, align = "left", fill = T1, maxW = 190 }

    -- ============ PRAWA KOLUMNA: KARTY (x 440..857, pola 472..830) ============
    local CX = 651

    -- KARTA 1: TEMPERATURY (y 122..472, pola 253..338 i 357..443)
    sc:text{ text = "TEMPERATURY", x = CX, y = 160, size = 23, weight = 800, align = "center", fill = T1, maxW = 360 }
    sc:text{ text = "TEMP. ZEWN.", x = 508, y = 296, size = 19, weight = 800, align = "left", fill = T2, maxW = 170 }
    sc:text{ text = Draw.bind("zewn2", { format = "%s °C" }), x = 790, y = 296, size = 30, weight = 800, align = "right", fill = T1, maxW = 220 }
    sc:text{ text = "ŚRED. ZEWN.", x = 508, y = 400, size = 19, weight = 800, align = "left", fill = T2, maxW = 170 }
    sc:text{ text = Draw.bind("sred2", { format = "%s °C" }), x = 790, y = 400, size = 30, weight = 800, align = "right", fill = T1, maxW = 220 }

    -- KARTA 2: SPRĘŻARKA (y 508..965, pola 639..724, 743..829, 848..933)
    sc:text{ text = "SPRĘŻARKA", x = CX, y = 560, size = 23, weight = 800, align = "center", fill = T1, maxW = 360 }
    sc:text{ text = "CZĘSTOTL.", x = 508, y = 682, size = 19, weight = 800, align = "left", fill = T2, maxW = 170 }
    sc:text{ text = Draw.bind("czest", { format = "%s Hz" }), x = 790, y = 682, size = 30, weight = 800, align = "right", fill = T1, maxW = 220 }
    sc:text{ text = "DEFROST", x = 508, y = 786, size = 19, weight = 800, align = "left", fill = T2, maxW = 170 }
    sc:text{ text = Draw.bind("defrost"), x = 790, y = 786, size = 30, weight = 800, align = "right", fill = T1, maxW = 220 }
    sc:text{ text = "STOPNIO-MIN.", x = 508, y = 890, size = 19, weight = 800, align = "left", fill = T2, maxW = 170 }
    sc:text{ text = Draw.bind("stopnie"), x = 790, y = 890, size = 30, weight = 800, align = "right", fill = T1, maxW = 220 }

    -- KARTA 3: CWU / GRZAŁKA (y 998..1455, pola 1129..1215, 1233..1319, 1338..1423)
    sc:text{ text = "CWU / GRZAŁKA", x = CX, y = 1050, size = 23, weight = 800, align = "center", fill = T1, maxW = 360 }
    sc:text{ text = "CWU", x = 508, y = 1172, size = 19, weight = 800, align = "left", fill = T2, maxW = 170 }
    sc:text{ text = Draw.bind("cwu2", { format = "%s °C" }), x = 790, y = 1172, size = 30, weight = 800, align = "right", fill = T1, maxW = 220 }
    sc:text{ text = "CZAS GRZAŁKI", x = 508, y = 1276, size = 19, weight = 800, align = "left", fill = T2, maxW = 170 }
    sc:text{ text = Draw.bind("grzalka", { format = "%s" }), x = 790, y = 1276, size = 30, weight = 800, align = "right", fill = T1, maxW = 220 }
    sc:text{ text = "WSPÓŁ. PRACY", x = 508, y = 1380, size = 19, weight = 800, align = "left", fill = T2, maxW = 170 }
    sc:text{ text = Draw.bind("wspol"), x = 790, y = 1380, size = 30, weight = 800, align = "right", fill = T1, maxW = 220 }

    -- KARTA 4: PODSUMOWANIE (y 1490..1811)
    sc:text{ text = "PODSUMOWANIE", x = CX, y = 1555, size = 22, weight = 800, align = "center", fill = T1, maxW = 380 }
    -- pole 1: PRIORYTET (zamiast STAN PRACY), pole 2: PRACA, pole 3: STAN PRACY
    sc:text{ text = "PRIORYTET", x = 508, y = 1675, size = 17, weight = 800, align = "left", fill = T4, maxW = 150 }
    sc:text{ text = Draw.bind("prio_big"), x = 790, y = 1673, size = 26, weight = 800, align = "right", fill = POM, maxW = 230 }
    sc:text{ text = "SPREŻARKA STAN", x = 508, y = 1787, size = 15, weight = 800, align = "left", fill = T4, maxW = 200 }
    sc:text{ text = Draw.bind("praca2"), x = 790, y = 1785, size = 26, weight = 800, align = "right", fill = ZIEL, maxW = 230 }
    sc:text{ text = "STAN PRACY", x = 508, y = 1899, size = 17, weight = 800, align = "left", fill = T4, maxW = 150 }
    sc:text{ text = Draw.bind("stan2"), x = 790, y = 1897, size = 26, weight = 800, align = "right", fill = T1, maxW = 230 }

    -- ============ POMPA KW: lewy dolny rog ============
    sc:text{ text = "POMPA", x = 60, y = 1848, size = 17, weight = 800, align = "left", fill = T2, maxW = 150 }
    sc:text{ text = Draw.bind("pompa_kw", { format = "%s kW" }), x = 60, y = 1882, size = 30, weight = 800, align = "left", fill = T3, maxW = 190 }

    -- ============ ANIMACJA: PRZEPLYW ============
    -- jednostka zewnetrzna -> pompa
    sc:path{ d = "M 207 400 L 207 596", stroke = NIEB, sw = 4, cap = "round", opacity = 0.85,
        flow = { speed = { bind = "flow_speed", range = { 0, 100 }, to = { 0, 40 }, tween = 1200 }, dash = { 2, 14 } } }
    -- pompa -> zasobnik
    sc:path{ d = "M 207 876 L 207 1070", stroke = CZERW, sw = 4, cap = "round", opacity = 0.85,
        flow = { speed = { bind = "flow_speed", range = { 0, 100 }, to = { 0, 40 }, tween = 1200 }, dash = { 2, 14 } } }
    -- zasobnik -> dom
    sc:path{ d = "M 207 1352 L 207 1540", stroke = NIEB, sw = 4, cap = "round", opacity = 0.85,
        flow = { speed = { bind = "flow_speed", range = { 0, 100 }, to = { 0, 40 }, tween = 1200 }, dash = { 2, 14 } } }

end, {
    values = function()
        local gabin = nval("TEMPERATURA_DOM") or 0
        local zewn = nval("TEMPETATURA_ZEWN") or 0
        local sred = nval("SRED_TEMP_ZEWN") or 0
        local zasil = nval("TEMPERATURA_ZASILANIA") or 0
        local powr = nval("TEMPERATURA_POWROTU") or 0
        local prio = sval("PRIORYTET")
        local cwu = nval("CWU") or 0
        local stopnie = sval("STOPNIOMINUTY")
        local czest = nval("CZESTOTLIWOSC_SPREZARKI") or 0
        local spr = sval("SPREZARKA_STAN")
        local defr = sval("DEFROST")
        local grz = nval("CZAS_GRZALKI") or 0
        local wsp = nval("WSPOLCZYNNIK_PRACY") or 0

        local flow = czest
        if flow > 100 then flow = 100 end
        if flow < 0 then flow = 0 end

        local suma = nval("SUMA")
        local suma_txt = "-"
        if suma ~= nil then
            suma_txt = string.format("%.2f", suma)
        end

        return {
            pompa_kw = suma_txt,
            gabin = tval("TEMPERATURA_DOM"),
            zewn = tval("TEMPETATURA_ZEWN"),
            sred_zewn = tval("SRED_TEMP_ZEWN"),
            zasil = tval("TEMPERATURA_ZASILANIA"),
            powr = tval("TEMPERATURA_POWROTU"),
            priorytet = (prio ~= "" and prio or "-"),
            zewn2 = tval("TEMPETATURA_ZEWN"),
            sred2 = tval("SRED_TEMP_ZEWN"),
            cwu2 = tval("CWU"),
            prio_big = (prio ~= "" and prio or "-"),
            stan2 = (spr ~= "" and spr or "-"),
            praca2 = (spr ~= "" and spr or "-"),
            prio_badge = (prio ~= "" and prio or "-"),
            cwu = tval("CWU"),
            stopnie = (stopnie ~= "" and stopnie or "-"),
            czest = tval("CZESTOTLIWOSC_SPREZARKI"),
            spr_stan = (spr ~= "" and spr or "-"),
            stan_praca = (spr ~= "" and spr or "-"),
            defrost = (defr ~= "" and defr or "-"),
            grzalka = tval("CZAS_GRZALKI"),
            wspol = (function()
                local w = nval("WSPOLCZYNNIK_PRACY")
                if w == nil then return "-" end
                return string.format("%.2f", w)
            end)(),
            flow_speed = flow,
        }
    end,
})

end)
