-- modules/zamel.lua — licznik Supla ZAMEL MEW-01: dzis / miesiac / rok
-- Czyta sumy calkowite z pluginu @vclu/supla-power-meter i liczy delty.
-- Pobrana energia = sensor "energy", oddana = "reverseEnergy" (kWh, sumy calkowite).

local PLUGIN_ID = "@vclu/supla-power-meter"

-- VirtualNumbery z persist: trzymaja wartosc po reloadzie/restarcie vCLU.
local e_dzis = VirtualNumber:new("ZAMEL_POBRANA_DZIS", { initial = 0, unit = "kWh", persist = true })
local e_mies = VirtualNumber:new("ZAMEL_POBRANA_MIESIAC", { initial = 0, unit = "kWh", persist = true })
local e_rok  = VirtualNumber:new("ZAMEL_POBRANA_ROK", { initial = 0, unit = "kWh", persist = true })
local r_dzis = VirtualNumber:new("ZAMEL_ODDANA_DZIS", { initial = 0, unit = "kWh", persist = true })
local r_mies = VirtualNumber:new("ZAMEL_ODDANA_MIESIAC", { initial = 0, unit = "kWh", persist = true })
local r_rok  = VirtualNumber:new("ZAMEL_ODDANA_ROK", { initial = 0, unit = "kWh", persist = true })

-- Wybor okresu wykresow: "dni" / "miesiace" / "lata" (wspolny dla dashboardu)
local tryb_okres = VirtualText:new("ZAMEL_TRYB", { initial = "dni", maxLength = 16, persist = true })

-- Stan licznika: punkty startowe okresow (sumy calkowite w chwili poczatku okresu).
local st = persist("zamel_licznik", {
    dzien = "", miesiac = "", rok = "",
    pob_start_dzien = 0, pob_start_miesiac = 0, pob_start_rok = 0,
    odd_start_dzien = 0, odd_start_miesiac = 0, odd_start_rok = 0,
})

local supla = nil
local function plugin()
    if not supla then supla = Plugin.getPlugin(PLUGIN_ID) end
    return supla
end

local function odczyt(id)
    local p = plugin()
    if not p then return nil end
    local s = p:get(id)
    if not s then return nil end
    local ok, v = pcall(function() return s:get() end)
    if ok and type(v) == "number" then return v end
    return nil
end

-- Suma z historii (zamelhist) dla okresu: dzien "RRRR-MM-DD", miesiac "RRRR-MM", rok "RRRR".
local hist_mod = nil
local function historia()
    if not hist_mod then
        local ok, h = pcall(require, "zamelhist")
        if ok and type(h) == "table" then hist_mod = h end
    end
    return hist_mod
end

local function suma_z_historii(dzien, miesiac, rok)
    local h = historia()
    if not h then return nil, nil end
    local pob, odd = 0, 0
    local znaleziono = false
    for _, r in ipairs(h.dni or {}) do
        if r[1] == dzien then pob = pob + r[2]; odd = odd + r[3]; znaleziono = true end
    end
    if not znaleziono then return nil, nil end
    return pob, odd
end

local function suma_mies_z_historii(miesiac)
    local h = historia()
    if not h then return nil, nil end
    for _, r in ipairs(h.mies or {}) do
        if r[1] == miesiac then return r[2], r[3] end
    end
    return nil, nil
end

local function suma_rok_z_historii(rok)
    local h = historia()
    if not h then return nil, nil end
    for _, r in ipairs(h.lata or {}) do
        if r[1] == rok then return r[2], r[3] end
    end
    return nil, nil
end

-- Sumy calkowite na koncu historii CSV (24.12.2026 13:00). Sluza do doliczenia
-- energii zuzytej po eksporcie pliku.
local hist_end_pob = 13214.57878
local hist_end_odd = 12337.38412

local function przelicz()
    local pob = odczyt("energy")
    local odd = odczyt("reverseEnergy")
    if not pob and not odd then return end

    local t = os.date("*t")
    local dzien = string.format("%04d-%02d-%02d", t.year, t.month, t.day)
    local miesiac = string.format("%04d-%02d", t.year, t.month)
    local rok = string.format("%04d", t.year)

    -- nowy dzien: zapamietaj sume jako punkt startowy
    if st.dzien ~= dzien then
        st.dzien = dzien
        st.pob_start_dzien = pob or 0
        st.odd_start_dzien = odd or 0
    end
    -- nowy miesiac
    if st.miesiac ~= miesiac then
        st.miesiac = miesiac
        st.pob_start_miesiac = pob or 0
        st.odd_start_miesiac = odd or 0
    end
    -- nowy rok
    if st.rok ~= rok then
        st.rok = rok
        st.pob_start_rok = pob or 0
        st.odd_start_rok = odd or 0
    end

    if pob then
        e_dzis:setValue(math.max(0, pob - (st.pob_start_dzien or 0)))
        e_mies:setValue(math.max(0, pob - (st.pob_start_miesiac or 0)))
        e_rok:setValue(math.max(0, pob - (st.pob_start_rok or 0)))
    end
    if odd then
        r_dzis:setValue(math.max(0, odd - (st.odd_start_dzien or 0)))
        r_mies:setValue(math.max(0, odd - (st.odd_start_miesiac or 0)))
        r_rok:setValue(math.max(0, odd - (st.odd_start_rok or 0)))
    end

    -- Uzupelnienie z historii CSV: dla biezacego okresu wartosc = suma z historii
    -- + roznica miedzy biezaca suma a suma na koncu historii.
    -- Dzieki temu "dzis/miesiac/rok" sa poprawne od pierwszego uruchomienia.
    if pob and hist_end_pob then
        local hp = suma_z_historii(dzien)
        if hp then
            local v = hp + math.max(0, pob - hist_end_pob)
            e_dzis:setValue(math.max(0, v))
        end
        local hm = suma_mies_z_historii(miesiac)
        if hm then
            local v = hm + math.max(0, pob - hist_end_pob)
            e_mies:setValue(math.max(0, v))
        end
        local hr = suma_rok_z_historii(rok)
        if hr then
            local v = hr + math.max(0, pob - hist_end_pob)
            e_rok:setValue(math.max(0, v))
        end
    end
    if odd and hist_end_odd then
        local ho = suma_z_historii(dzien)
        local hd = select(2, suma_z_historii(dzien))
        if hd then
            local v = hd + math.max(0, odd - hist_end_odd)
            r_dzis:setValue(math.max(0, v))
        end
        local hmo = select(2, suma_mies_z_historii(miesiac))
        if hmo then
            local v = hmo + math.max(0, odd - hist_end_odd)
            r_mies:setValue(math.max(0, v))
        end
        local hro = select(2, suma_rok_z_historii(rok))
        if hro then
            local v = hro + math.max(0, odd - hist_end_odd)
            r_rok:setValue(math.max(0, v))
        end
    end
end

-- expose liczb (dashboard + glos)
expose(e_dzis, "number", { name = "Energia pobrana dziś", path = "zamel:pobrana_dzis", readonly = true, history = false })
expose(e_mies, "number", { name = "Energia pobrana miesiąc", path = "zamel:pobrana_miesiac", readonly = true, history = false })
expose(e_rok,  "number", { name = "Energia pobrana rok", path = "zamel:pobrana_rok", readonly = true, history = false })
expose(r_dzis, "number", { name = "Energia oddana dziś", path = "zamel:oddana_dzis", readonly = true, history = false })
expose(r_mies, "number", { name = "Energia oddana miesiąc", path = "zamel:oddana_miesiac", readonly = true, history = false })
expose(r_rok,  "number", { name = "Energia oddana rok", path = "zamel:oddana_rok", readonly = true, history = false })

-- pierwszy przeliczenie po 6 s (plugin laduje sie po modulach), potem co 60 s
EventBus:getShared():setTimeout(function() przelicz() end, 6000)
setInterval(function() przelicz() end, 60000)

print("[ZAMEL] moduł licznika energii gotowy")

-- ===== HISTORIA (z CSV Supli, plik modules/zamelhist.lua) =====
-- Probki dla :bars() w dashboardzie. Kazda probka: { t = unix seconds, v = wartosc }.
-- Uzywamy sum SKUMULOWANYCH, a wykres z agg="delta" sam liczy przyrost w kazdym slupku.
local hist = nil
local function historia()
    if not hist then
        local ok, h = pcall(require, "zamelhist")
        if ok and type(h) == "table" then hist = h end
    end
    return hist
end

-- zamiana "RRRR-MM-DD" na unix seconds (polnoc lokalna)
local function unix_z_daty(s)
    local y, m, d = s:match("^(%d+)-(%d+)-(%d+)$")
    if not y then return nil end
    return os.time({ year = tonumber(y), month = tonumber(m), day = tonumber(d), hour = 0, min = 0, sec = 0 })
end

-- Probki dzienne (skumulowane: suma narastajaco) - dla agg="delta"
local function probki_dni(pobrana)
    local h = historia()
    if not h or not h.dni then return {} end
    local out, suma = {}, 0
    for _, r in ipairs(h.dni) do
        local t = unix_z_daty(r[1])
        if t then
            suma = suma + (pobrana and r[2] or r[3])
            out[#out + 1] = { t = t, v = suma }
        end
    end
    return out
end

-- Probki miesieczne (skumulowane)
local function probki_mies(pobrana)
    local h = historia()
    if not h or not h.mies then return {} end
    local out, suma = {}, 0
    for _, r in ipairs(h.mies) do
        local y, m = r[1]:match("^(%d+)-(%d+)$")
        if y then
            local t = os.time({ year = tonumber(y), month = tonumber(m), day = 1, hour = 0, min = 0, sec = 0 })
            suma = suma + (pobrana and r[2] or r[3])
            out[#out + 1] = { t = t, v = suma }
        end
    end
    return out
end

-- Probki roczne (skumulowane)
local function probki_lata(pobrana)
    local h = historia()
    if not h or not h.lata then return {} end
    local out, suma = {}, 0
    for _, r in ipairs(h.lata) do
        local y = tonumber(r[1])
        if y then
            local t = os.time({ year = y, month = 1, day = 1, hour = 0, min = 0, sec = 0 })
            suma = suma + (pobrana and r[2] or r[3])
            out[#out + 1] = { t = t, v = suma }
        end
    end
    return out
end

_G.__zamel_probki_dni_p = function() return probki_dni(true) end
_G.__zamel_probki_dni_o = function() return probki_dni(false) end
_G.__zamel_probki_mies_p = function() return probki_mies(true) end
_G.__zamel_probki_mies_o = function() return probki_mies(false) end
_G.__zamel_probki_lata_p = function() return probki_lata(true) end
_G.__zamel_probki_lata_o = function() return probki_lata(false) end

print("[ZAMEL] historia wczytana: " .. tostring(historia() and #(historia().dni or {}) or 0) .. " dni")

expose(tryb_okres, "text", { name = "Okres wykresu ZAMEL", path = "zamel:tryb", readonly = false })

-- Funkcja dla dashboardu: aktualny wybor okresu wykresow.
return {
    getTryb = function() return tryb_okres:getValue() end,
    setTryb = function(v) tryb_okres:setValue(v) end,
}
