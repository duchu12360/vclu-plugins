-- modules/jasnosc.lua — JEDYNY wlasciciel VirtualNumber JASNOSC_TRYB.
-- 0 = automat (6:00-18:00 dzien), 1 = dzien (jasny), 2 = noc (ciemny).
-- Strony dashboardow czytaja tryb przez require("jasnosc") — NIE tworza wlasnego VirtualNumber.

local tryb_obj = VirtualNumber:new("JASNOSC_TRYB", { initial = 0, persist = true })

local M = {}

function M.raw()
    local v = 0
    pcall(function()
        local x = tryb_obj:getValue()
        if x and tonumber(x) then v = tonumber(x) end
    end)
    return v
end

function M.dzien()
    local v = M.raw()
    if v == 1 then return true end
    if v == 2 then return false end
    local h = 12
    local ok, hh = pcall(function() return os.date("*t").hour end)
    if ok and type(hh) == "number" then h = hh end
    return h >= 6 and h < 18
end

function M.ustaw(v)
    local n = tonumber(v) or 0
    tryb_obj:setValue(n)
    return n
end

-- zmiana z dashboardu (JASNOŚĆ) dziala przez ustawa(); panel urzadzen moze zmieniac tryb (kontrolka)
expose(tryb_obj, "number", { name = "Jasność — tryb wyglądu", path = "jasnosc:tryb", readonly = false, history = false })

return M
