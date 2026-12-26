-- modules/pogoda2_show.lua — przelacznik drugiej sceny STACJI POGODY (pogoda_2 scalona w pogoda_3).
-- 0 = ukryta, 1 = pokazana. persist = true, zeby zostalo po odswiezeniu i restarcie.
local stan = VirtualNumber:new("POGODA2_OPEN", { initial = 0, persist = true, min = 0, max = 1, step = 1 })

local M = {}

function M.raw()
    local v = 0
    pcall(function()
        local x = stan:getValue()
        if x and tonumber(x) then v = tonumber(x) end
    end)
    if v ~= 1 then v = 0 end
    return v
end

function M.open()
    return M.raw() == 1
end

function M.toggle()
    local n = 1 - M.raw()
    pcall(function() stan:setValue(n) end)
    return n
end

expose(stan, "number", { name = "Pogoda 2 — pokazana", path = "pogoda:pokaz", readonly = false, history = false })

return M
