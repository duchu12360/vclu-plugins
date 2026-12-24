--- Tests for the energy-periods plugin.
--
-- Run from the repository root:
--   lua plugins/energy-periods/test.lua
--
-- The plugin reads a lifetime counter from another plugin's sensor and keeps
-- the counter value at the start of the current day, month and year. What is
-- checked here: the period value is the difference, it falls back to 0 on a new
-- period, a counter that goes backwards restarts the periods, and the history
-- points are cumulative counters a dashboard can draw with agg = "delta".

local here = arg[0]:match("^(.*)[/\\][^/\\]+$") or "."
local harness = dofile(here .. "/../../test/harness.lua")
local check = harness.check

local env = harness.install()

--------------------------------------------------------------------------------
-- A STAND-IN METER PLUGIN (the runtime's Plugin.getPlugin is not in the harness)
--------------------------------------------------------------------------------

-- What the meter answers next; the test swaps it between ticks.
local meter = { forward = nil, reverse = nil }

local meterPlugin = {
    get = function(_, id)
        if id == "energy" then
            return { get = function() return meter.forward end }
        elseif id == "reverseEnergy" then
            return { get = function() return meter.reverse end }
        end
        return nil
    end
}

Plugin.getPlugin = function(id)
    if id == "@vclu/supla-power-meter" then return meterPlugin end
    return nil
end

--------------------------------------------------------------------------------
-- LOAD
--------------------------------------------------------------------------------

local plugin = dofile(here .. "/init.lua")
local config = {
    sourcePlugin = "@vclu/supla-power-meter",
    forwardSensor = "energy",
    reverseSensor = "reverseEnergy",
    price = 0.75,
    interval = 60
}
plugin.config = config
plugin._init(config)

local function sensor(id) return env.sensors[id].get() end

--------------------------------------------------------------------------------
-- BEFORE THE FIRST READING
--------------------------------------------------------------------------------

check("today is nil before the first reading", sensor("today") == nil)
check("month is nil before the first reading", sensor("month") == nil)
check("year is nil before the first reading", sensor("year") == nil)
check("ready is 0 before the first reading", sensor("ready") == 0)
check("the getters still return numbers", plugin:getToday() == 0 and plugin:getMonth() == 0)

--------------------------------------------------------------------------------
-- FIRST READING: the periods start here, so they are 0
--------------------------------------------------------------------------------

meter.forward = 13000
meter.reverse = 12000
env.tick("periods")

check("today is 0 at the first reading of a period", sensor("today") == 0)
check("month is 0 at the first reading", sensor("month") == 0)
check("year is 0 at the first reading", sensor("year") == 0)
check("ready is 1 after the first reading", sensor("ready") == 1)
check("the registry object is updated", env.objects["energy"].today == 0)

--------------------------------------------------------------------------------
-- THE COUNTER GROWS: the periods follow it
--------------------------------------------------------------------------------

meter.forward = 13012.5
meter.reverse = 12003.25
env.tick("periods")

check("today is the difference", sensor("today") == 12.5)
check("month is the difference", sensor("month") == 12.5)
check("year is the difference", sensor("year") == 12.5)
check("today reverse is the difference", sensor("todayReverse") == 3.25)
check("cost today is the energy times the price", sensor("costToday") == 12.5 * 0.75)

--------------------------------------------------------------------------------
-- THE METER GOES OFFLINE: the last reading is kept, the periods do not jump
--------------------------------------------------------------------------------

meter.forward = nil
meter.reverse = nil
env.tick("periods")

check("a missing reading keeps today", sensor("today") == 12.5)
check("a missing reading keeps the reverse energy", sensor("todayReverse") == 3.25)

-- Supla answers with 0 while the meter is offline
meter.forward = 0
meter.reverse = 0
env.tick("periods")

check("a 0 counter keeps today", sensor("today") == 12.5)
check("a 0 counter keeps the reverse energy", sensor("todayReverse") == 3.25)

--------------------------------------------------------------------------------
-- THE COUNTER GOES BACKWARDS: the periods start again from the new counter
--------------------------------------------------------------------------------

meter.forward = 500
meter.reverse = 400
env.tick("periods")

check("a counter that went backwards restarts today at 0", sensor("today") == 0)
check("a counter that went backwards restarts the year at 0", sensor("year") == 0)

meter.forward = 507
meter.reverse = 400
env.tick("periods")

check("after the restart today counts from the new counter", sensor("today") == 7)

--------------------------------------------------------------------------------
-- HISTORY: cumulative points, one per day
--------------------------------------------------------------------------------

local history = plugin:getHistory("day")
check("the history has a point for today", #history >= 1)
local last = history[#history]
check("the last point is the lifetime counter", last and last.v == 507)
check("the reverse history has its own points", type(plugin:getHistory("day", "reverse")) == "table")
check("the last point carries a timestamp", last and type(last.t) == "number" and last.t > 0)

-- A dashboard draws it with agg = "delta": vCLU works out the per-bucket value.
check("the history is stored in the plugin KV store", type(env.kv["history:day"]) == "table")

--------------------------------------------------------------------------------
-- PERSISTENCE: the period starts survive a reload
--------------------------------------------------------------------------------

local saved = env.kv["start"]
check("the period starts are saved in the KV store", type(saved) == "table")
check("the saved day start is today's counter", saved and saved.day and saved.day.date ~= nil)
check("the saved month start is there", saved and saved.month and saved.month.month ~= nil)

os.exit(harness.report())
