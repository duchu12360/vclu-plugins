--- Tests for the rekuperator-grenton plugin.
--
-- Run from the repository root:
--   lua plugins/rekuperator-grenton/test.lua
--
-- The CLU objects are read through _:get("CLU<serial>.MOD<number>"):getValue().

local here = arg[0]:match("^(.*)[/\\][^/\\]+$") or "."
local harness = dofile(here .. "/../../test/harness.lua")
local check = harness.check

-- Registry stand-in: one table of values per object path.
local registry = {}
local writes = {}

local env = harness.install()

-- The harness has no _:get(); the plugin reads its GATE objects through it.
_G._ = {
    get = function(_, path)
        local v = registry[path]
        if v == nil then return nil end
        return {
            getValue = function() return v end,
            setValue = function(_, newValue)
                writes[#writes + 1] = { path = path, value = newValue }
                registry[path] = newValue
            end
        }
    end
}

local reku = dofile(here .. "/init.lua")
local config = { clu = "CLU501000171", interval = 60, deltaSzyba = 1.0 }
reku._init(config)

local function setAll(values)
    for k, v in pairs(values) do
        registry["CLU501000171." .. k] = v
    end
end

local function clearAll()
    for k in pairs(registry) do registry[k] = nil end
end

--------------------------------------------------------------------------------
-- Init
--------------------------------------------------------------------------------

check("the poller starts", env.pollers.read and env.pollers.read.started)
check("registry object before the first reading", env.objects.rekuperator and env.objects.rekuperator.ready == false)
-- "mode" is a control as well as a reading, so it is registered twice on purpose.
local duplicates = { mode = true }
local missing = {}
for _, id in ipairs({ "supplyTemp", "extractTemp", "outdoorTemp", "exhaustTemp", "panelTemp",
    "humidity", "panelHumidity", "filter", "supplyFlow", "extractFlow", "heatRecovery", "on", "ready" }) do
    if not env.sensors[id] then missing[#missing + 1] = id end
end
check("all sensors registered", #missing == 0)
check("no sensor clobbered", #env.clobbered == 0)
check("controls registered", env.sensors.power ~= nil and env.sensors.power.set ~= nil
    and env.sensors.mode ~= nil and env.sensors.mode.set ~= nil)

--------------------------------------------------------------------------------
-- Reading
--------------------------------------------------------------------------------

setAll({
    MOD0800 = 22.1, MOD1571 = 18.5, MOD2232 = 43, MOD3076 = 58,
    MOD3697 = 1, MOD5215 = 55, MOD5578 = 50, MOD6483 = 2,
    MOD6905 = 6.3, MOD8223 = 21.6, MOD9218 = 43
})

local ran, got = env.tick("read")
check("a tick succeeds", ran and got and got.err == nil)
check("supply temperature", reku:getSupplyTemp() == 18.5)
check("extract temperature", reku:getExtractTemp() == 21.6)
check("outdoor temperature", reku:getOutdoorTemp() == 6.3)
check("humidity", reku:getHumidity() == 43)
check("filter", reku:getFilter() == 58)
check("mode", reku:getMode() == 2)
check("running from the flow", reku:isOn() == true)
check("ready and last update", reku:isReady() and reku:getLastUpdate() > 0 and reku:getLastError() == nil)

-- Heat recovery: (18.5 - 6.3) / (21.6 - 6.3) = 0.7974, minus 0.01 -> 78%
check("heat recovery in percent", reku:getHeatRecovery() == 79)
check("exhaust derived from the extract", reku:getExhaustTemp() == 9.4)

check("sensors read the state", env.sensors.supplyTemp.get() == 18.5 and env.sensors.humidity.get() == 43
    and env.sensors.on.get() == 1 and env.sensors.mode.get() == 2)
local obj = env.objects.rekuperator
check("registry object updated", obj.ready == true and obj.supplyTemp == 18.5 and obj.heatRecovery == 79
    and obj.on == true and obj.mode == 2)
local up = env.emitsOf("rekuperator:updated")
check("updated emitted, throttled", #up == 1 and up[1].data.supplyTemp == 18.5 and up[1].opts.throttle == 60000)

--------------------------------------------------------------------------------
-- Off and missing readings
--------------------------------------------------------------------------------

setAll({ MOD5578 = 0, MOD5215 = 0 })
env.tick("read")
check("no flow means off", reku:isOn() == false and env.sensors.on.get() == 0)

clearAll()
local _, off = env.tick("read")
check("no objects: the tick still runs", off and off.err == nil)
check("no reading: last values kept", reku:getSupplyTemp() == 18.5)
check("no reading sets the error", reku:getLastError() ~= nil)

--------------------------------------------------------------------------------
-- Controls
--------------------------------------------------------------------------------

setAll({ MOD0800 = 22.1, MOD1571 = 18.5, MOD3697 = 1, MOD5578 = 50, MOD6483 = 2, MOD6905 = 6.3, MOD8223 = 21.6 })
env.tick("read")

writes = {}
env.sensors.power:set(0)
check("power off writes 0 to MOD3697", writes[#writes] and writes[#writes].path == "CLU501000171.MOD3697"
    and writes[#writes].value == 0)
check("power off is reflected in the sensor", env.sensors.power.get() == 0)

env.sensors.power:set(1)
check("power on writes 2 to MOD3697", writes[#writes].value == 2 and env.sensors.power.get() == 1)

env.sensors.mode:set(4)
check("mode 4 writes MOD6483", writes[#writes].path == "CLU501000171.MOD6483" and writes[#writes].value == 4)
env.sensors.mode:set(9)
check("an unknown mode falls back to 2", writes[#writes].value == 2)

env.clearEmits()
env.pollers.read.onError("timeout")
check("onError: event and last error", #env.emitsOf("rekuperator:error") == 1
    and env.emitsOf("rekuperator:error")[1].data.error == "timeout" and reku:getLastError() == "timeout")

--------------------------------------------------------------------------------
-- Timers and cleanup
--------------------------------------------------------------------------------

env.timers = {}
reku._cleanup()
check("cleanup stops the poller", env.pollers.read.started == false)

local env2 = harness.install()
local bare = dofile(here .. "/init.lua")
bare._init({ clu = "CLU501000171", interval = 60 })
check("init without config defaults", env2.pollers.read and env2.pollers.read.started)
check("cleanup without a poller", pcall(bare._cleanup))

os.exit(harness.report())
