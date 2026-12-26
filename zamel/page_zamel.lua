-- Dashboard ZAMEL — licznik Supla ZAMEL MEW-01
-- Energia pobrana/oddana: dzis, miesiac, rok + wykresy slupkowe z historii (CSV Supli).
-- Historia w modules/zamelhist.lua (814 dni, 27 miesiecy, 3 lata).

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

local hist = require("zamelhist")

-- zamiana "RRRR-MM-DD" na unix seconds
local function unix_z_daty(s)
    local y, m, d = s:match("^(%d+)-(%d+)-(%d+)$")
    if not y then return nil end
    return os.time({ year = tonumber(y), month = tonumber(m), day = tonumber(d), hour = 23, min = 59, sec = 0 })
end

-- probki skumulowane (suma narastajaco) - wykres z agg="delta" liczy przyrost
local function probki(dni, pobrana)
    local out, suma = {}, 0
    for _, r in ipairs(dni) do
        local t = unix_z_daty(r[1])
        if t then
            suma = suma + (pobrana and r[2] or r[3])
            out[#out + 1] = { t = t, v = suma }
        end
    end
    return out
end

local function probki_mies(pobrana)
    local out, suma = {}, 0
    for _, r in ipairs(hist.mies) do
        local y, m = r[1]:match("^(%d+)-(%d+)$")
        if y then
            local t = os.time({ year = tonumber(y), month = tonumber(m), day = 1, hour = 0, min = 0, sec = 0 })
            suma = suma + (pobrana and r[2] or r[3])
            out[#out + 1] = { t = t, v = suma }
        end
    end
    return out
end

local function probki_lata(pobrana)
    local out, suma = {}, 0
    for _, r in ipairs(hist.lata) do
        local y = tonumber(r[1])
        if y then
            local t = os.time({ year = y, month = 1, day = 1, hour = 0, min = 0, sec = 0 })
            suma = suma + (pobrana and r[2] or r[3])
            out[#out + 1] = { t = t, v = suma }
        end
    end
    return out
end

-- Wybor okresu wykresow: czytany z rejestru (VirtualText ZAMEL_TRYB w modules/zamel.lua)
local zamel_mod = nil
local function mod()
    if not zamel_mod then
        local ok, m = pcall(require, "zamel")
        if ok and type(m) == "table" then zamel_mod = m end
    end
    return zamel_mod
end

local function wybor()
    local m = mod()
    if m and m.getTryb then
        local ok, v = pcall(m.getTryb)
        if ok and v ~= nil and v ~= "" then return tostring(v) end
    end
    local v = nil
    pcall(function()
        local o = _registry:get("zamel:tryb")
        if o and o.getValue then v = o:getValue() end
    end)
    if v == nil or v == "" then return "dni" end
    return tostring(v)
end

local function ustaw_wybor(v)
    local m = mod()
    if m and m.setTryb then
        local ok = pcall(m.setTryb, v)
        if ok then return end
    end
    local ok = pcall(function()
        local o = _registry:get("zamel:tryb")
        if o then o:setValue(v) end
    end)
    if not ok then
        pcall(function()
            local obj = _:get("ZAMEL_TRYB")
            if obj then obj:setValue(v) end
        end)
    end
end

Dashboard.dynamic("zamel", function(s)
    local _dzien = _jasnosc_mod.dzien()
    s:name("ZAMEL")
    s:auth("session")
    s:remote()
    s:theme(_motyw(_dzien))
    s:tabGroup("ŁUKASZ_finał")
    s:section("ENERGIA POBRANA")

s:status("p1", "DZIŚ", "lightning-charge", function() return _registry:value("zamel:pobrana_dzis") end, "kWh", { decimals = 2 })
s:status("p2", "TEN MIESIĄC", "calendar-month", function() return _registry:value("zamel:pobrana_miesiac") end, "kWh", { decimals = 2 })
s:status("p3", "TEN ROK", "calendar", function() return _registry:value("zamel:pobrana_rok") end, "kWh", { decimals = 2 })

s:group("ENERGIA ODDANA")
s:status("o1", "DZIŚ", "lightning-charge", function() return _registry:value("zamel:oddana_dzis") end, "kWh", { decimals = 2 })
s:status("o2", "TEN MIESIĄC", "calendar-month", function() return _registry:value("zamel:oddana_miesiac") end, "kWh", { decimals = 2 })
s:status("o3", "TEN ROK", "calendar", function() return _registry:value("zamel:oddana_rok") end, "kWh", { decimals = 2 })

s:group("HISTORIA")

s:bars("bd_p", "POBRANA — OSTATNIE 30 DNI", function() return probki(hist.dni, true) end,
    { range = "30d", bucket = "1d", agg = "delta", unit = "kWh", decimals = 2, color = "#4caf50" })
s:bars("bd_o", "ODDANA — OSTATNIE 30 DNI", function() return probki(hist.dni, false) end,
    { range = "30d", bucket = "1d", agg = "delta", unit = "kWh", decimals = 2, color = "#ff9800" })

s:bars("bm_p", "POBRANA — MIESIĄCE", function() return probki_mies(true) end,
    { range = "366d", bucket = "1mo", agg = "delta", unit = "kWh", decimals = 1, color = "#4caf50" })
s:bars("bm_o", "ODDANA — MIESIĄCE", function() return probki_mies(false) end,
    { range = "366d", bucket = "1mo", agg = "delta", unit = "kWh", decimals = 1, color = "#ff9800" })

-- LATA: tabela z 3 wierszami (wykres slupkowy nie ma podzialu rocznego)
s:table("bl_t", "POBRANA / ODDANA — LATA", function()
    local out = {}
    for _, r in ipairs(hist.lata) do
        out[#out + 1] = { rok = r[1], pobrana = r[2], oddana = r[3] }
    end
    return out
end, { columns = {
    { key = "rok", label = "Rok" },
    { key = "pobrana", label = "Pobrana", unit = "kWh", decimals = 1, align = "right" },
    { key = "oddana", label = "Oddana", unit = "kWh", decimals = 1, align = "right" },
}, sort = "rok", desc = true })

end)

