--- Tests for the zamel-licznik plugin.
--
-- Run from the repository root:
--   lua plugins/zamel-licznik/test.lua
--
-- Supla Direct Link answers a JSON list of phases with the readings of the
-- meter: powerActive, current, voltage and the two cumulative counters.

local here = arg[0]:match("^(.*)[/\\][^/\\]+$") or "."
local harness = dofile(here .. "/../../test/harness.lua")
local check = harness.check

local function phases(fwd, rev)
    return {
        phases = {
            { voltage = 230, current = 1, powerActive = 200,
              totalForwardActiveEnergy = fwd, totalReverseActiveEnergy = rev },
            { voltage = 231, current = 2, powerActive = 400,
              totalForwardActiveEnergy = fwd, totalReverseActiveEnergy = rev },
            { voltage = 232, current = 3, powerActive = 600,
              totalForwardActiveEnergy = fwd, totalReverseActiveEnergy = rev }
        }
    }
end

local reply = phases(10000, 2000)

local env = harness.install({
    http = function() return { status = 200, json = reply } end
})

local z = dofile(here .. "/init.lua")
z._init({ directUrl = "http://192.168.1.50/direct/1/abc/read", interval = 30, price = 0.75 })

local function sensor(id) return env.sensors[id].get() end

--------------------------------------------------------------------------------
-- Init
--------------------------------------------------------------------------------

check("the poller starts", env.pollers.fetch and env.pollers.fetch.started)
check("registry object before the first reading", env.objects.licznik and env.objects.licznik.ready == false)
for _, id in ipairs({ "power", "current", "voltage", "frequency", "energy", "reverseEnergy",
    "today", "month", "year", "todayReverse", "monthReverse", "yearReverse",
    "costToday", "costMonth", "costYear", "connected", "ready" }) do
    if not env.sensors[id] then check("sensor " .. id, false) end
end
check("no sensor clobbered", #env.clobbered == 0)
check("period sensors are nil before the first reading", sensor("today") == nil and sensor("year") == nil)

--------------------------------------------------------------------------------
-- First reading
--------------------------------------------------------------------------------

local ran, got = env.tick("fetch")
check("a tick succeeds", ran and got and got.err == nil)
check("phases summed: power", z:getPower() == 1200)
check("voltage averaged", env.sensors.voltage.get() == 231)
check("cumulative energy summed", z:getEnergy() == 30000 and z:getReverseEnergy() == 6000)
check("first reading: periods start at zero", z:getToday() == 0 and z:getMonth() == 0 and z:getYear() == 0)
check("ready and connected", z:isReady() and z:isConnected() and z:getLastError() == nil)
check("connected sensor", sensor("connected") == 1 and sensor("ready") == 1)
check("registry object updated", env.objects.licznik.ready == true and env.objects.licznik.power == 1200)
local up = env.emitsOf("zamel-licznik:updated")
check("updated emitted, throttled", #up == 1 and up[1].opts.throttle == 60000)

--------------------------------------------------------------------------------
-- Growth becomes the period values
--------------------------------------------------------------------------------

reply = phases(10010, 2000)
env.tick("fetch")
check("today grows by the delta", z:getToday() == 30)
check("month and year follow", z:getMonth() == 30 and z:getYear() == 30)
check("cost from the price", z:getCostToday() == 30 * 0.75)

reply = phases(10010, 2005)
env.tick("fetch")
check("reverse energy today", z:getTodayReverse() == 15)
check("forward unchanged", z:getToday() == 30)

--------------------------------------------------------------------------------
-- History points
--------------------------------------------------------------------------------

local days = z:getHistory("day")
check("one day point so far", #days == 1 and days[1].v == 30030)
check("history point has a timestamp", days[1].t and days[1].t > 0)
local rev = z:getHistory("day", "reverse")
check("reverse history point", #rev == 1 and rev[1].v == 6015)
check("month history", #z:getHistory("month") == 1)
check("year history", #z:getHistory("year") == 1)

--------------------------------------------------------------------------------
-- Errors and offline
--------------------------------------------------------------------------------

env.clearEmits()
env.pollers.fetch.onError("timeout")
check("onError: event and last error", #env.emitsOf("zamel-licznik:error") == 1
    and env.emitsOf("zamel-licznik:error")[1].data.error == "timeout" and z:getLastError() == "timeout")

reply = { connected = false }
env.tick("fetch")
check("no phases: not connected", z:isConnected() == false and sensor("connected") == 0)
check("no phases: last reading kept", z:getEnergy() == 30030)

reply = phases(10010, 2005)
env.tick("fetch")
check("a good reading clears the error", z:isConnected() and z:getLastError() == nil)

--------------------------------------------------------------------------------
-- A counter that goes backwards
--------------------------------------------------------------------------------

reply = phases(50, 2005)
env.tick("fetch")
check("a reset counter restarts the periods", z:getToday() == 0 and z:getMonth() == 0)

--------------------------------------------------------------------------------
-- Config and cleanup
--------------------------------------------------------------------------------

local env2 = harness.install()
local bare = dofile(here .. "/init.lua")
bare._init({ directUrl = "" })
local sawError = false
for _, line in ipairs(env2.log) do
    if line:find("directUrl", 1, true) then sawError = true end
end
check("no directUrl: no poller, an error", env2.pollers.fetch == nil and sawError)

z._cleanup()
check("cleanup stops the poller", env.pollers.fetch.started == false)
check("cleanup without a poller", pcall(bare._cleanup))

os.exit(harness.report())
