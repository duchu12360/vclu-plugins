-- Dashboard PANELE 6 — FOTOWOLTAIKA (nowe tapety pionowe 880x1173).
-- Tapeta: panele2_tlo (noc) / panele2_tlo_jasne (dzien).
-- Karty na rysunku: panele PV (102-260), inwerter (372-530),
-- dom (644-800), siec (916-1072), pasek podsumowania (1104-1136).
-- Dane: AFORE (CLU521000483.afore_*) + ZAMEL (zamel:pobrana_*/oddana_*).

local _jasnosc_mod = require("jasnosc")
local os = os

local function nval(name)
    local ok, v = pcall(function()
        return Wire.variable("CLU521000483", name)()
    end)
    if not ok or v == nil then return nil end
    if type(v) == "number" then return v end
    local t = tostring(v)
    local n = tonumber(t)
    if n then return n end
    local m = string.match(t, "-?%d+[%.,]?%d*")
    if not m then return nil end
    m = string.gsub(m, ",", ".")
    return tonumber(m)
end

local function sval(name)
    local ok, v = pcall(function()
        return Wire.variable("CLU521000483", name)()
    end)
    if not ok or v == nil then return "" end
    return tostring(v)
end

local function zval(name)
    local ok, v = pcall(function()
        return _registry:value("zamel:" .. name)
    end)
    if not ok or v == nil then return 0 end
    return tonumber(tostring(v)) or 0
end

local function _motyw(d)
    return {
        accent = d and "#1FA88E" or "#27C2A8",
        background = d and "#F2F5F8" or "#141A21",
        cardBg = d and "#FFFFFF" or "#1B2430",
        text = d and "#141A21" or "#E6EDF3",
    }
end

local s = Dashboard.new("panele_6")
local _dzien = _jasnosc_mod.dzien()
    s:name("PANELE")
    s:auth("session")
    s:remote()
    s:theme(_motyw(_dzien))
    s:tabGroup("ŁUKASZ_finał")
    s:width("normal")
    s:columns(1)
    s:section("")

s:scene("panele6", "", function(sc)
    sc:size(880, 1940)

    -- ============ PALETA (zalezna od pory dnia) ============
    local T1 = _dzien and "#0f1b2d" or "#ffffff"
    local T2 = _dzien and "#3f5266" or "#c7d4e0"
    local T3 = _dzien and "#1a7a86" or "#5fe3c9"
    local T4 = _dzien and "#5a6d80" or "#8fa0b0"
    local TLO = _dzien and "#f1f5f8" or "#0a101c"
    local ZIEL = _dzien and "#1f8a5c" or "#3ee08f"
    local POM = _dzien and "#b8741a" or "#ffb347"
    local NIEB = _dzien and "#2f6f9e" or "#5cc8ff"

    -- ============ TLO ============
    sc:rect{ x = 0, y = 0, w = 880, h = 1940, fill = TLO }
    sc:image{ href = _dzien and "media:panele2_tlo_jasne" or "media:panele2_tlo", x = 0, y = 0, w = 880, h = 1940 }

    -- ============ GORNE PLAKIETKI (y 28..88) ============
    sc:text{ text = Draw.bind("prod_badge", { format = "%s kW" }), x = 110, y = 58, size = 28, weight = 700, align = "center", fill = ZIEL, maxW = 150 }
    sc:text{ text = Draw.bind("status_inw"), x = 300, y = 58, size = 24, weight = 700, align = "center", fill = NIEB, maxW = 140 }
    sc:text{ text = Draw.bind("aktualizacja", { format = "AKTUALIZACJA: %s" }), x = 858, y = 58, size = 23, weight = 700, align = "right", fill = T4, maxW = 400 }

    -- ============ LEWA KOLUMNA: KARTY (x 22..407, tekst od x 232) ============
    -- KARTA 1: PANELE PV (y 122..397)
    sc:text{ text = "PANELE PV", x = 255, y = 195, size = 23, weight = 700, align = "left", fill = T1, maxW = 165 }
    sc:text{ text = Draw.bind("moc", { format = "%s W" }), x = 255, y = 250, size = 39, weight = 700, align = "left", fill = POM, maxW = 150 }

    -- KARTA 2: INWERTER (y 600..874)
    sc:text{ text = "INWERTER", x = 232, y = 672, size = 23, weight = 700, align = "left", fill = T1, maxW = 165 }
    sc:text{ text = Draw.bind("dzis", { format = "%s kWh" }), x = 232, y = 720, size = 39, weight = 700, align = "left", fill = T1, maxW = 165 }
    sc:text{ text = "DZISIAJ", x = 232, y = 762, size = 22, weight = 700, align = "left", fill = T4, maxW = 165 }

    -- KARTA 3: DOM (y 1075..1351) — szeroka czesc karty od x 60
    sc:text{ text = "DOM", x = 232, y = 1112, size = 24, weight = 700, align = "left", fill = T1, maxW = 170 }
    sc:text{ text = "AUTOKONSUMPCJA", x = 232, y = 1148, size = 17, weight = 700, align = "left", fill = T2, maxW = 170 }
    sc:text{ text = Draw.bind("autokons", { format = "%s%%" }), x = 232, y = 1186, size = 34, weight = 700, align = "left", fill = T3, maxW = 170 }
    sc:text{ text = "POBRANA DZISIAJ", x = 232, y = 1236, size = 17, weight = 700, align = "left", fill = T2, maxW = 170 }
    sc:text{ text = Draw.bind("pobrana_dzis", { format = "%s kWh" }), x = 232, y = 1276, size = 30, weight = 700, align = "left", fill = T1, maxW = 170 }

    -- KARTA 4: DO SIECI (y 1542..1811)
    sc:text{ text = "DO SIECI", x = 210, y = 1612, size = 23, weight = 700, align = "left", fill = T1, maxW = 165 }
    sc:text{ text = Draw.bind("o_dzis", { format = "%s kWh" }), x = 210, y = 1660, size = 39, weight = 700, align = "left", fill = ZIEL, maxW = 190 }
    sc:text{ text = "ODDANA DZISIAJ", x = 232, y = 1702, size = 22, weight = 700, align = "left", fill = T4, maxW = 165 }

    -- ============ PRAWA KOLUMNA: KARTY (x 440..857, pola 472..830) ============
    -- uklad: etykieta i wartosc w JEDNEJ LINII, para wysrodkowana w polu (srodek x 651)
    local CX = 651

    -- KARTA 1: PANELE PV (y 122..472, pola 253..338 i 357..443)
    sc:text{ text = "PANELE PV", x = CX, y = 160, size = 25, weight = 700, align = "center", fill = T1, maxW = 340 }
    sc:text{ text = "MIESIAC", x = 508, y = 296, size = 22, weight = 700, align = "left", fill = T2, maxW = 140 }
    sc:text{ text = Draw.bind("mies", { format = "%s kWh" }), x = 790, y = 296, size = 30, weight = 700, align = "right", fill = ZIEL, maxW = 220 }
    sc:text{ text = "ROK", x = 508, y = 400, size = 22, weight = 700, align = "left", fill = T2, maxW = 140 }
    sc:text{ text = Draw.bind("rok", { format = "%s kWh" }), x = 790, y = 400, size = 30, weight = 700, align = "right", fill = NIEB, maxW = 220 }

    -- KARTA 2: ENERGIA POBRANA (y 508..965, pola 639..724, 743..829, 848..933)
    sc:text{ text = "ENERGIA POBRANA", x = CX, y = 560, size = 25, weight = 700, align = "center", fill = T1, maxW = 340 }
    sc:text{ text = "DZISIAJ", x = 508, y = 682, size = 22, weight = 700, align = "left", fill = T2, maxW = 170 }
    sc:text{ text = Draw.bind("p_dzis", { format = "%s kWh" }), x = 790, y = 682, size = 30, weight = 700, align = "right", fill = T1, maxW = 220 }
    sc:text{ text = "MIESIAC", x = 508, y = 786, size = 22, weight = 700, align = "left", fill = T2, maxW = 170 }
    sc:text{ text = Draw.bind("p_mies", { format = "%s kWh" }), x = 790, y = 786, size = 30, weight = 700, align = "right", fill = T1, maxW = 220 }
    sc:text{ text = "TEN ROK", x = 508, y = 890, size = 22, weight = 700, align = "left", fill = T2, maxW = 170 }
    sc:text{ text = Draw.bind("p_rok", { format = "%s kWh" }), x = 790, y = 890, size = 30, weight = 700, align = "right", fill = T1, maxW = 220 }

    -- KARTA 3: ENERGIA ODDANA (y 998..1455, pola 1129..1215, 1233..1319, 1338..1423)
    sc:text{ text = "ENERGIA ODDANA", x = CX, y = 1050, size = 25, weight = 700, align = "center", fill = T1, maxW = 340 }
    sc:text{ text = "DZISIAJ", x = 508, y = 1172, size = 22, weight = 700, align = "left", fill = T2, maxW = 170 }
    sc:text{ text = Draw.bind("o_dzis2", { format = "%s kWh" }), x = 800, y = 1172, size = 30, weight = 700, align = "right", fill = T1, maxW = 220 }
    sc:text{ text = "MIESIAC", x = 508, y = 1276, size = 22, weight = 700, align = "left", fill = T2, maxW = 170 }
    sc:text{ text = Draw.bind("o_mies", { format = "%s kWh" }), x = 790, y = 1276, size = 30, weight = 700, align = "right", fill = T1, maxW = 220 }
    sc:text{ text = "TEN ROK", x = 508, y = 1380, size = 22, weight = 700, align = "left", fill = T2, maxW = 170 }
    sc:text{ text = Draw.bind("o_rok", { format = "%s kWh" }), x = 790, y = 1380, size = 30, weight = 700, align = "right", fill = T1, maxW = 220 }

    -- KARTA 4: BILANS (y 1490..1811)
    sc:text{ text = "BILANS / HISTORIA PODSUMOWANIE", x = CX, y = 1555, size = 24, weight = 700, align = "center", fill = T1, maxW = 380 }
    sc:text{ text = Draw.bind("rok_label", { format = "ROK %s:" }), x = CX, y = 1615, size = 22, weight = 700, align = "center", fill = T2, maxW = 340 }
    sc:text{ text = "POBRANA", x = 560, y = 1665, size = 19, weight = 700, align = "center", fill = T4, maxW = 150 }
    sc:text{ text = Draw.bind("bil_pobr", { format = "%s kWh" }), x = 560, y = 1712, size = 27, weight = 700, align = "center", fill = T1, maxW = 170 }
    sc:text{ text = "ODDANA", x = 740, y = 1665, size = 19, weight = 700, align = "center", fill = T4, maxW = 150 }
    sc:text{ text = Draw.bind("bil_odd", { format = "%s kWh" }), x = 740, y = 1712, size = 27, weight = 700, align = "center", fill = T1, maxW = 170 }

    -- ============ ANIMACJA: PRZEPLYW ============
    sc:path{ d = "M 207 400 L 207 596", stroke = ZIEL, sw = 4, cap = "round", opacity = 0.85,
        flow = { speed = { bind = "flow_speed", range = { 0, 100 }, to = { 0, 40 }, tween = 1200 }, dash = { 2, 14 } } }
    sc:path{ d = "M 207 876 L 207 1070", stroke = ZIEL, sw = 4, cap = "round", opacity = 0.85,
        flow = { speed = { bind = "flow_speed", range = { 0, 100 }, to = { 0, 40 }, tween = 1200 }, dash = { 2, 14 } } }
    sc:path{ d = "M 207 1352 L 207 1540", stroke = NIEB, sw = 4, cap = "round", opacity = 0.85,
        flow = { speed = { bind = "flow_speed", range = { 0, 100 }, to = { 0, 40 }, tween = 1200 }, dash = { 2, 14 } } }

    local puls = sc:group{ x = 108, y = 718, behave = { type = "pulse", period = 3.0, scale = { 0.97, 1.03 }, opacity = { 0.25, 0.75 } } }
    puls:rect{ x = -46, y = -46, w = 92, h = 92, r = 14, stroke = NIEB, sw = 2, opacity = 0.35 }

end, {
    values = function()
        local moc = nval("afore_generation_power") or 0
        local prod = nval("afore_generation_value") or 0
        local mies = nval("afore_generation_month") or 0
        local rok = nval("afore_generation_year") or 0
        local st = sval("afore_warning_status")
        local ak = sval("afore_updated_at")

        local p_dzis = zval("pobrana_dzis")
        local p_mies = zval("pobrana_miesiac")
        local p_rok = zval("pobrana_rok")
        local o_dzis = zval("oddana_dzis")
        local o_mies = zval("oddana_miesiac")
        local o_rok = zval("oddana_rok")

        local zuzycie = p_dzis + prod
        local autok = 0
        if zuzycie > 0 then autok = (zuzycie - o_dzis) / zuzycie * 100 end
        if autok < 0 then autok = 0 end
        if autok > 100 then autok = 100 end

        local flow = moc
        if flow > 6000 then flow = flow / 6000 * 100 end
        if flow > 100 then flow = 100 end
        if flow < 0 then flow = 0 end

        return {
            moc = string.format("%.0f", moc),
            prod_badge = string.format("%.2f", moc / 1000),
            dzis = string.format("%.2f", prod),
            p_dzis = string.format("%.2f", p_dzis),
            p_mies = string.format("%.2f", p_mies),
            p_rok = string.format("%.1f", p_rok),
            o_dzis = string.format("%.2f", o_dzis),
            o_mies = string.format("%.2f", o_mies),
            o_rok = string.format("%.1f", o_rok),
            autokons = string.format("%.0f", autok),
            status_inw = (st ~= "" and st or "-"),
            aktualizacja = (ak ~= "" and ak or "-"),
            pasek = string.format("%.2f", p_dzis + o_dzis),
            suma_m = string.format("%.1f / %.1f", mies, o_mies),
            suma_r = string.format("%.1f / %.1f", rok, o_rok),
            pobrana_dzis = string.format("%.2f", p_dzis),
            mies = string.format("%.1f", mies),
            rok = string.format("%.1f", rok),
            o_dzis2 = string.format("%.2f", o_dzis),
            bil_pobr = string.format("%.0f", p_rok),
            bil_odd = string.format("%.0f", o_rok),
            rok_label = os.date("%Y"),
            flow_speed = flow,
        }
    end,
})

s:build()
