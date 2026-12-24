--- Energy Periods Plugin for vCLU
-- Energy today / this month / this year from an energy meter plugin, plus a
-- history the dashboard can draw as bars.
--
-- @module plugins.energy-periods
--
-- ## What it does
--
-- A meter plugin (for example `@vclu/supla-power-meter`) publishes a lifetime
-- counter in kWh. This plugin keeps the counter value at the start of the
-- current day, month and year, and publishes the difference as
--
--   * today / month / year          - energy taken from the grid
--   * todayReverse / monthReverse / yearReverse - energy sent back
--   * costToday / costMonth / costYear         - when `price` is set
--
-- It also remembers one point per day (and per month, per year) in its own
-- KV store, so a dashboard can draw the history with `:bars` and `agg = "delta"`.
--
-- ## Expose API usage
--
-- ```lua
-- local ep = Plugin.getPlugin("@vclu/energy-periods")
--
-- expose(ep:get("today"), "number", {
--     name = "Energia dziś", unit = "kWh", readonly = true,
--     device_class = "energy", state_class = "measurement"
-- })
-- ```

--------------------------------------------------------------------------------
-- PLUGIN REGISTRATION
--------------------------------------------------------------------------------

local ep = Plugin:new("energy-periods", {
    name = "Energy Periods",
    version = "1.0.0",
    description = "Energy today, this month, this year and a daily history from a meter plugin"
})

--------------------------------------------------------------------------------
-- STATE
--------------------------------------------------------------------------------

local state = {
    ready = false,
    lastUpdate = 0,
    lastError = nil,

    -- lifetime counters as last read from the meter plugin
    forward = nil,
    reverse = nil,

    -- counters at the start of the current period
    startDay = nil,     -- { date = "RRRR-MM-DD", forward = n, reverse = n }
    startMonth = nil,   -- { month = "RRRR-MM",   forward = n, reverse = n }
    startYear = nil,    -- { year  = "RRRR",      forward = n, reverse = n }

    -- last value published for each period
    today = 0, month = 0, year = 0,
    todayReverse = 0, monthReverse = 0, yearReverse = 0,
    costToday = 0, costMonth = 0, costYear = 0,

    price = 0,
    sourcePlugin = nil
}

local poller = nil
local timer = nil

--------------------------------------------------------------------------------
-- HELPERS
--------------------------------------------------------------------------------

local function todayKey()
    return os.date("%Y-%m-%d")
end

local function monthKey()
    return os.date("%Y-%m")
end

local function yearKey()
    return os.date("%Y")
end

-- A counter is never negative: a meter that reports 0 while offline must not
-- make the period value jump. Keep the last real reading instead.
local function realCounter(new, last)
    if type(new) == "number" and new > 0 then return new end
    return last
end

-- Read a sensor of another plugin, read-only. Returns nil when the plugin is
-- not loaded, has no such sensor, or the sensor has no value yet.
local function readSensor(pluginId, sensorId)
    if not pluginId or pluginId == "" or not sensorId or sensorId == "" then
        return nil
    end
    local ok, other = pcall(Plugin.getPlugin, pluginId)
    if not ok or not other then return nil end
    local ok2, sensor = pcall(function() return other:get(sensorId) end)
    if not ok2 or not sensor then return nil end
    local ok3, value = pcall(function() return sensor:get() end)
    if not ok3 then return nil end
    if type(value) ~= "number" then return nil end
    return value
end

--------------------------------------------------------------------------------
-- HISTORY (one point per day / month / year, kept in the plugin KV store)
--------------------------------------------------------------------------------

-- The store holds cumulative counters: a dashboard reads them with
-- agg = "delta" and vCLU works out what each bucket added. That keeps the
-- stored table small and lets the same points feed every bucket size.
local function historyKey(kind)
    return "history:" .. kind
end

local function loadHistory(kind)
    local list = ep:kvGet(historyKey(kind), nil)
    if type(list) ~= "table" then return {} end
    return list
end

local function saveHistory(kind, list)
    ep:kvSet(historyKey(kind), list)
end

-- Record the counter for the current bucket. The last point is replaced while
-- the bucket is still the same, so the day's point grows through the day.
local function recordPoint(kind, key, forward, reverse)
    if not forward then return end
    local list = loadHistory(kind)
    local last = list[#list]
    local point = { key = key, forward = forward, reverse = reverse or 0 }
    if last and last.key == key then
        list[#list] = point
    else
        list[#list + 1] = point
        -- keep the store bounded: two years of days, five years of months
        local limit = kind == "day" and 800 or (kind == "month" and 120 or 20)
        while #list > limit do
            table.remove(list, 1)
        end
    end
    saveHistory(kind, list)
end

--------------------------------------------------------------------------------
-- PERIOD RESET
--------------------------------------------------------------------------------

-- On a new day / month / year the period starts from the counter as it is now,
-- so the period value falls back to 0 instead of carrying yesterday's energy.
local function rollPeriods(forward, reverse)
    local day, month, year = todayKey(), monthKey(), yearKey()

    if not state.startDay or state.startDay.date ~= day then
        state.startDay = { date = day, forward = forward or 0, reverse = reverse or 0 }
        ep:log("info", "new day: " .. day)
        ep:emit("energy-periods:day", { date = day })
    end
    if not state.startMonth or state.startMonth.month ~= month then
        state.startMonth = { month = month, forward = forward or 0, reverse = reverse or 0 }
        ep:log("info", "new month: " .. month)
    end
    if not state.startYear or state.startYear.year ~= year then
        state.startYear = { year = year, forward = forward or 0, reverse = reverse or 0 }
        ep:log("info", "new year: " .. year)
    end
end

local function persistPeriods()
    ep:kvSet("start", {
        day = state.startDay,
        month = state.startMonth,
        year = state.startYear
    })
end

local function restorePeriods()
    local saved = ep:kvGet("start", nil)
    if type(saved) ~= "table" then return end
    state.startDay = saved.day
    state.startMonth = saved.month
    state.startYear = saved.year
end

--------------------------------------------------------------------------------
-- COMPUTE
--------------------------------------------------------------------------------

local function diff(counter, start)
    if not counter or not start then return 0 end
    local d = counter - start
    if d < 0 then return 0 end
    return d
end

local function compute()
    local forward = readSensor(state.sourcePlugin, state.forwardSensor)
    local reverse = readSensor(state.sourcePlugin, state.reverseSensor)

    if not forward and not reverse then
        state.lastError = "no reading from " .. tostring(state.sourcePlugin)
        return false
    end

    -- A 0 from the meter plugin means "offline" (Supla answers without phases),
    -- not a counter that went back to zero: keep the last reading.
    if forward == 0 then forward = nil end
    if reverse == 0 then reverse = nil end

    -- A counter that went backwards means the meter was replaced or reset:
    -- start the periods again from the new counter instead of reporting 0.
    if state.forward and forward and forward < state.forward then
        ep:log("warn", "meter counter went backwards, restarting periods")
        state.startDay = nil
        state.startMonth = nil
        state.startYear = nil
    end

    state.forward = realCounter(forward, state.forward)
    state.reverse = realCounter(reverse, state.reverse)

    rollPeriods(state.forward, state.reverse)

    state.today = diff(state.forward, state.startDay and state.startDay.forward)
    state.month = diff(state.forward, state.startMonth and state.startMonth.forward)
    state.year = diff(state.forward, state.startYear and state.startYear.forward)

    state.todayReverse = diff(state.reverse, state.startDay and state.startDay.reverse)
    state.monthReverse = diff(state.reverse, state.startMonth and state.startMonth.reverse)
    state.yearReverse = diff(state.reverse, state.startYear and state.startYear.reverse)

    state.costToday = state.today * state.price
    state.costMonth = state.month * state.price
    state.costYear = state.year * state.price

    -- History points: the cumulative counter at the end of each bucket.
    recordPoint("day", todayKey(), state.forward, state.reverse)
    recordPoint("month", monthKey(), state.forward, state.reverse)
    recordPoint("year", yearKey(), state.forward, state.reverse)

    state.ready = true
    state.lastUpdate = os.time()
    state.lastError = nil

    persistPeriods()

    ep:updateObject("energy", {
        ready = true,
        today = state.today,
        month = state.month,
        year = state.year,
        todayReverse = state.todayReverse,
        monthReverse = state.monthReverse,
        yearReverse = state.yearReverse,
        costToday = state.costToday,
        costMonth = state.costMonth,
        costYear = state.costYear,
        price = state.price,
        forward = state.forward or 0,
        reverse = state.reverse or 0,
        lastUpdate = state.lastUpdate
    })

    ep:emit("energy-periods:updated", {
        today = state.today,
        month = state.month,
        year = state.year
    }, { throttle = 60000 })

    return true
end

--------------------------------------------------------------------------------
-- INITIALIZATION
--------------------------------------------------------------------------------

ep:onInit(function(config)
    state.sourcePlugin = ep:coerceString(config.sourcePlugin, "@vclu/supla-power-meter")
    state.forwardSensor = ep:coerceString(config.forwardSensor, "energy")
    state.reverseSensor = ep:coerceString(config.reverseSensor, "reverseEnergy")
    state.price = ep:coerceNumber(config.price, 0)

    local interval = ep:coerceNumber(config.interval, 60)

    ep:logSafe("info", "Initializing", {
        sourcePlugin = state.sourcePlugin,
        forwardSensor = state.forwardSensor,
        reverseSensor = state.reverseSensor,
        interval = interval
    })

    ep:upsertObject("energy", {
        ready = false,
        today = 0, month = 0, year = 0,
        todayReverse = 0, monthReverse = 0, yearReverse = 0,
        costToday = 0, costMonth = 0, costYear = 0,
        price = state.price,
        forward = 0, reverse = 0,
        lastUpdate = 0
    })

    restorePeriods()

    ---------------------------------------------------------------------------
    -- SENSORS (for the expose API)
    ---------------------------------------------------------------------------

    ep:sensor("today", function() return state.ready and state.today or nil end)
    ep:sensor("month", function() return state.ready and state.month or nil end)
    ep:sensor("year", function() return state.ready and state.year or nil end)
    ep:sensor("todayReverse", function() return state.ready and state.todayReverse or nil end)
    ep:sensor("monthReverse", function() return state.ready and state.monthReverse or nil end)
    ep:sensor("yearReverse", function() return state.ready and state.yearReverse or nil end)
    ep:sensor("costToday", function() return state.ready and state.costToday or nil end)
    ep:sensor("costMonth", function() return state.ready and state.costMonth or nil end)
    ep:sensor("costYear", function() return state.ready and state.costYear or nil end)
    ep:sensor("ready", function() return state.ready and 1 or 0 end)

    ---------------------------------------------------------------------------
    -- POLLER
    ---------------------------------------------------------------------------

    poller = ep:poller("periods", {
        interval = interval * 1000,
        immediate = true,
        timeout = 5000,
        retry = { maxAttempts = 1 },

        onTick = function(done)
            local ok, err = pcall(compute)
            if not ok then
                done(nil, tostring(err))
                return
            end
            done()
        end,

        onError = function(err)
            state.lastError = err
            ep:log("error", "Periods failed: " .. tostring(err))
        end
    })

    poller:start()

    -- The meter plugin loads after this one: one delayed pass picks up its
    -- first reading without waiting for the whole interval.
    timer = ep:setTimeout(6000, function()
        pcall(compute)
    end)
end)

ep:onCleanup(function()
    if poller then poller:stop() end
    if timer then ep:clearTimer(timer) end
    ep:log("info", "Energy Periods stopped")
end)

--------------------------------------------------------------------------------
-- PUBLIC API
--------------------------------------------------------------------------------

function ep:isReady()
    return state.ready
end

function ep:getLastError()
    return state.lastError
end

function ep:getToday()
    return state.today
end

function ep:getMonth()
    return state.month
end

function ep:getYear()
    return state.year
end

function ep:getTodayReverse()
    return state.todayReverse
end

function ep:getMonthReverse()
    return state.monthReverse
end

function ep:getYearReverse()
    return state.yearReverse
end

function ep:getCostToday()
    return state.costToday
end

function ep:getCostMonth()
    return state.costMonth
end

function ep:getCostYear()
    return state.costYear
end

function ep:getPrice()
    return state.price
end

function ep:getLastUpdate()
    return state.lastUpdate
end

-- Cumulative points for one bucket size: kind is "day", "month" or "year".
-- Each point is { t = unix seconds, v = lifetime counter in kWh }.
-- kind is "day", "month" or "year"; series is "forward" (default) or "reverse".
function ep:getHistory(kind, series)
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

function ep:getData()
    return {
        ready = state.ready,
        today = state.today,
        month = state.month,
        year = state.year,
        todayReverse = state.todayReverse,
        monthReverse = state.monthReverse,
        yearReverse = state.yearReverse,
        costToday = state.costToday,
        costMonth = state.costMonth,
        costYear = state.costYear,
        price = state.price,
        forward = state.forward or 0,
        reverse = state.reverse or 0,
        lastUpdate = state.lastUpdate,
        lastError = state.lastError
    }
end

function ep:refresh()
    if poller then
        poller:poll()
    end
end

return ep
