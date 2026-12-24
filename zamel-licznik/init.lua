--[[
    Licznik ZAMEL (Supla) - plugin dla vCLU

    Licznik energii ZAMEL MEW-01 czytany przez Supla Direct Link (bez
    logowania i bez tokena). Plugin liczy dziś / miesiąc / rok z narastającego
    licznika kWh i zapisuje punkty historii (dzienną, miesięczną, roczną).

    Uzycie w module:

        local z = Plugin.getPlugin("@vclu/zamel-licznik")
        expose(z:get("today"), "number", { name = "Energia dzis", unit = "kWh", readonly = true })
        expose(z:get("power"), "number", { name = "Moc", unit = "W", readonly = true })

    Direct Link Supla zwraca JSON z polami faz (powerActive, current, voltage,
    totalForwardActiveEnergy, totalReverseActiveEnergy). Plugin sumuje fazy.
]]

--------------------------------------------------------------------------------
-- PLUGIN REGISTRATION
--------------------------------------------------------------------------------

local plugin = Plugin:new("zamel-licznik", {
    name = "Licznik ZAMEL (Supla)",
    version = "1.0.0",
    description = "Licznik energii ZAMEL przez Supla Direct Links: moc, napiecie, prad, kWh i okresy"
})

--------------------------------------------------------------------------------
-- STATE
--------------------------------------------------------------------------------

local state = {
    directUrl = "",
    interval = 30,
    price = 0,
    ready = false,
    connected = false,
    lastUpdate = 0,
    lastError = nil,

    power = nil,
    current = nil,
    voltage = nil,
    frequency = nil,
    energy = nil,
    reverseEnergy = nil,

    today = 0, month = 0, year = 0,
    todayReverse = 0, monthReverse = 0, yearReverse = 0,
    costToday = 0, costMonth = 0, costYear = 0,

    startDay = nil, startMonth = nil, startYear = nil
}

local poller = nil
local timer = nil

--------------------------------------------------------------------------------
-- HELPERS
--------------------------------------------------------------------------------

local function num(v)
    if type(v) == "number" then return v end
    if type(v) == "string" then
        local n = tonumber(v)
        if n then return n end
    end
    return nil
end

local function todayKey() return os.date("%Y-%m-%d") end
local function monthKey() return os.date("%Y-%m") end
local function yearKey() return os.date("%Y") end

local function notifySensor(id)
    local s = plugin:get(id)
    if s and s._notify then s:_notify() end
end

local function notifyAll()
    for _, id in ipairs({ "power", "current", "voltage", "frequency", "energy", "reverseEnergy",
        "today", "month", "year", "todayReverse", "monthReverse", "yearReverse",
        "costToday", "costMonth", "costYear", "connected", "ready" }) do
        notifySensor(id)
    end
end

--------------------------------------------------------------------------------
-- HISTORY (plugin KV, cumulative counters)
--------------------------------------------------------------------------------

local function historyKey(kind) return "history:" .. kind end

local function loadHistory(kind)
    local list = plugin:kvGet(historyKey(kind), nil)
    if type(list) ~= "table" then return {} end
    return list
end

local function recordPoint(kind, key, forward, reverse)
    if not forward then return end
    local list = loadHistory(kind)
    local last = list[#list]
    local point = { key = key, forward = forward, reverse = reverse or 0 }
    if last and last.key == key then
        list[#list] = point
    else
        list[#list + 1] = point
        local limit = kind == "day" and 800 or (kind == "month" and 120 or 20)
        while #list > limit do table.remove(list, 1) end
    end
    plugin:kvSet(historyKey(kind), list)
end

--------------------------------------------------------------------------------
-- PERIODS
--------------------------------------------------------------------------------

local function persistPeriods()
    plugin:kvSet("start", {
        day = state.startDay,
        month = state.startMonth,
        year = state.startYear
    })
end

local function restorePeriods()
    local saved = plugin:kvGet("start", nil)
    if type(saved) ~= "table" then return end
    state.startDay = saved.day
    state.startMonth = saved.month
    state.startYear = saved.year
end

local function rollPeriods(forward, reverse)
    local day, month, year = todayKey(), monthKey(), yearKey()
    if not state.startDay or state.startDay.date ~= day then
        state.startDay = { date = day, forward = forward or 0, reverse = reverse or 0 }
    end
    if not state.startMonth or state.startMonth.month ~= month then
        state.startMonth = { month = month, forward = forward or 0, reverse = reverse or 0 }
    end
    if not state.startYear or state.startYear.year ~= year then
        state.startYear = { year = year, forward = forward or 0, reverse = reverse or 0 }
    end
end

local function diff(counter, start)
    if not counter or not start then return 0 end
    local d = counter - start
    if d < 0 then return 0 end
    return d
end

--------------------------------------------------------------------------------
-- COMPUTE
--------------------------------------------------------------------------------

local function compute(json)
    local power, current, voltage, frequency
    local forward, reverse

    local phases = json.phases
    if type(phases) ~= "table" then phases = { json } end

    local n = 0
    for _, ph in ipairs(phases) do
        if type(ph) == "table" then
            local p = num(ph.powerActive)
            if p then power = (power or 0) + p; n = n + 1 end
            local c = num(ph.current)
            if c then current = (current or 0) + c end
            local v = num(ph.voltage)
            if v then voltage = (voltage or 0) + v end
            local f = num(ph.frequency)
            if f then frequency = (frequency or 0) + f end
            local tf = num(ph.totalForwardActiveEnergy)
            if tf then forward = (forward or 0) + tf end
            local tr = num(ph.totalReverseActiveEnergy)
            if tr then reverse = (reverse or 0) + tr end
        end
    end

    if n == 0 then
        state.connected = false
        state.lastError = "no phases in the Supla reply"
        return false
    end

    state.connected = true
    state.power = power
    state.current = current
    state.voltage = voltage and (voltage / n) or nil
    state.frequency = frequency and (frequency / n) or nil

    if forward == 0 then forward = nil end
    if reverse == 0 then reverse = nil end

    if state.energy and forward and forward < state.energy then
        plugin:log("warn", "meter counter went backwards, restarting periods")
        state.startDay, state.startMonth, state.startYear = nil, nil, nil
    end

    if forward then state.energy = forward end
    if reverse then state.reverseEnergy = reverse end

    rollPeriods(state.energy, state.reverseEnergy)

    state.today = diff(state.energy, state.startDay and state.startDay.forward)
    state.month = diff(state.energy, state.startMonth and state.startMonth.forward)
    state.year = diff(state.energy, state.startYear and state.startYear.forward)
    state.todayReverse = diff(state.reverseEnergy, state.startDay and state.startDay.reverse)
    state.monthReverse = diff(state.reverseEnergy, state.startMonth and state.startMonth.reverse)
    state.yearReverse = diff(state.reverseEnergy, state.startYear and state.startYear.reverse)

    state.costToday = state.today * state.price
    state.costMonth = state.month * state.price
    state.costYear = state.year * state.price

    recordPoint("day", todayKey(), state.energy, state.reverseEnergy)
    recordPoint("month", monthKey(), state.energy, state.reverseEnergy)
    recordPoint("year", yearKey(), state.energy, state.reverseEnergy)

    state.ready = true
    state.lastUpdate = os.time()
    state.lastError = nil
    persistPeriods()

    plugin:updateObject("licznik", {
        ready = true,
        connected = true,
        power = state.power,
        current = state.current,
        voltage = state.voltage,
        frequency = state.frequency,
        energy = state.energy or 0,
        reverseEnergy = state.reverseEnergy or 0,
        today = state.today, month = state.month, year = state.year,
        todayReverse = state.todayReverse,
        monthReverse = state.monthReverse,
        yearReverse = state.yearReverse,
        costToday = state.costToday,
        costMonth = state.costMonth,
        costYear = state.costYear,
        lastUpdate = state.lastUpdate
    })

    plugin:emit("zamel-licznik:updated", {
        today = state.today, month = state.month, year = state.year
    }, { throttle = 60000 })

    notifyAll()
    return true
end

--------------------------------------------------------------------------------
-- INITIALIZATION
--------------------------------------------------------------------------------

plugin:onInit(function(config)
    state.directUrl = plugin:coerceString(config.directUrl, "")
    state.interval = plugin:coerceNumber(config.interval, 30)
    state.price = plugin:coerceNumber(config.price, 0)

    plugin:log("info", "Initializing ZAMEL meter")

    plugin:upsertObject("licznik", {
        ready = false,
        connected = false,
        power = 0, current = 0, voltage = 0, frequency = 0,
        energy = 0, reverseEnergy = 0,
        today = 0, month = 0, year = 0,
        todayReverse = 0, monthReverse = 0, yearReverse = 0,
        costToday = 0, costMonth = 0, costYear = 0,
        lastUpdate = 0
    })

    restorePeriods()

    plugin:sensor("power", function() return state.power end)
    plugin:sensor("current", function() return state.current end)
    plugin:sensor("voltage", function() return state.voltage end)
    plugin:sensor("frequency", function() return state.frequency end)
    plugin:sensor("energy", function() return state.energy end)
    plugin:sensor("reverseEnergy", function() return state.reverseEnergy end)
    plugin:sensor("today", function() return state.ready and state.today or nil end)
    plugin:sensor("month", function() return state.ready and state.month or nil end)
    plugin:sensor("year", function() return state.ready and state.year or nil end)
    plugin:sensor("todayReverse", function() return state.ready and state.todayReverse or nil end)
    plugin:sensor("monthReverse", function() return state.ready and state.monthReverse or nil end)
    plugin:sensor("yearReverse", function() return state.ready and state.yearReverse or nil end)
    plugin:sensor("costToday", function() return state.ready and state.costToday or nil end)
    plugin:sensor("costMonth", function() return state.ready and state.costMonth or nil end)
    plugin:sensor("costYear", function() return state.ready and state.costYear or nil end)
    plugin:sensor("connected", function() return state.connected and 1 or 0 end)
    plugin:sensor("ready", function() return state.ready and 1 or 0 end)

    if state.directUrl == "" then
        plugin:log("error", "directUrl is required")
        return
    end

    poller = plugin:poller("fetch", {
        interval = state.interval * 1000,
        immediate = true,
        timeout = 8000,
        retry = { maxAttempts = 1 },

        onTick = function(done)
            plugin:httpRequest({ url = state.directUrl, timeout = 7000 }, function(resp)
                if resp.err then
                    state.connected = false
                    done(nil, resp.err)
                    return
                end
                if type(resp.json) ~= "table" then
                    state.connected = false
                    done(nil, "invalid JSON from Supla")
                    return
                end
                local ok, err = pcall(compute, resp.json)
                if not ok then
                    done(nil, tostring(err))
                    return
                end
                done(nil, nil)
            end)
        end,

        onError = function(err)
            state.lastError = tostring(err)
            plugin:log("warn", "Read failed: " .. tostring(err))
            plugin:emit("zamel-licznik:error", { error = state.lastError })
            notifySensor("connected")
        end
    })

    poller:start()

    timer = plugin:setTimeout(6000, function()
        if poller then poller:trigger() end
    end)
end)

plugin:onCleanup(function()
    if poller then poller:stop() poller = nil end
    if timer then plugin:clearTimer(timer) timer = nil end
    plugin:log("info", "ZAMEL meter cleanup")
end)

--------------------------------------------------------------------------------
-- PUBLIC API
--------------------------------------------------------------------------------

function plugin:isReady() return state.ready end
function plugin:isConnected() return state.connected end
function plugin:getLastError() return state.lastError end
function plugin:getLastUpdate() return state.lastUpdate end
function plugin:getPower() return state.power end
function plugin:getEnergy() return state.energy or 0 end
function plugin:getReverseEnergy() return state.reverseEnergy or 0 end
function plugin:getToday() return state.today end
function plugin:getMonth() return state.month end
function plugin:getYear() return state.year end
function plugin:getTodayReverse() return state.todayReverse end
function plugin:getMonthReverse() return state.monthReverse end
function plugin:getYearReverse() return state.yearReverse end
function plugin:getCostToday() return state.costToday end
function plugin:getCostMonth() return state.costMonth end
function plugin:getCostYear() return state.costYear end
function plugin:getPrice() return state.price end

-- Cumulative points for one bucket size ("day", "month", "year") and series
-- ("forward" or "reverse"), as { t = unix seconds, v = counter in kWh }.
function plugin:getHistory(kind, series)
    kind = kind or "day"
    series = series or "forward"
    local list = loadHistory(kind)
    local out = {}
    for _, p in ipairs(list) do
        local y, m, d = p.key:match("^(%d%d%d%d)%-(%d%d)%-(%d%d)$")
        local t
        if y then
            t = os.time({ year = tonumber(y), month = tonumber(m), day = tonumber(d), hour = 23, min = 59, sec = 0 })
        else
            y, m = p.key:match("^(%d%d%d%d)%-(%d%d)$")
            if y then
                t = os.time({ year = tonumber(y), month = tonumber(m), day = 1, hour = 0, min = 0, sec = 0 })
            else
                y = p.key:match("^(%d%d%d%d)$")
                if y then
                    t = os.time({ year = tonumber(y), month = 1, day = 1, hour = 0, min = 0, sec = 0 })
                end
            end
        end
        if t then
            local v = series == "reverse" and (p.reverse or 0) or p.forward
            out[#out + 1] = { t = t, v = v }
        end
    end
    return out
end

function plugin:getData()
    return {
        ready = state.ready,
        connected = state.connected,
        power = state.power,
        current = state.current,
        voltage = state.voltage,
        frequency = state.frequency,
        energy = state.energy or 0,
        reverseEnergy = state.reverseEnergy or 0,
        today = state.today, month = state.month, year = state.year,
        todayReverse = state.todayReverse,
        monthReverse = state.monthReverse,
        yearReverse = state.yearReverse,
        costToday = state.costToday,
        costMonth = state.costMonth,
        costYear = state.costYear,
        price = state.price,
        lastUpdate = state.lastUpdate,
        lastError = state.lastError
    }
end

return plugin
