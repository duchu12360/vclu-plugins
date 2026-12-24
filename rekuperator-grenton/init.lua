--[[
    Rekuperator Grenton - plugin dla vCLU

    Rekuperator wentylacyjny podlaczony do CLU Grenton przez Modbus (bramka
    INO-288-D-01). Plugin czyta obiekty GATE_MODBUS z rejestru vCLU i wystawia
    je jako sensory oraz dwa sterowania: wlaczenie/wylaczenie i tryb pracy.

    Uzycie w module:

        local rek = Plugin.getPlugin("@vclu/rekuperator-grenton")

        expose(rek:get("supplyTemp"), "temperature", { name = "Nawiew", unit = "°C", readonly = true })
        expose(rek:get("mode"), "number", { name = "Tryb pracy" })
        expose(rek:get("power"), "switch", { name = "Rekuperator" })

    Zalozenia:
      * obiekty GATE_MODBUS sa tylko do odczytu z poziomu rejestru; zapis idzie
        przez setValue() obiektu (GATE_MODBUS_NUMBER) - tak samo, jak robi to
        dashboard wclu.
      * obiekt stanu (MOD3697) nie raportuje wartosci, wiec "pracuje" liczymy
        z przeplywu nawiewu (> 0).
]]

--------------------------------------------------------------------------------
-- PLUGIN REGISTRATION
--------------------------------------------------------------------------------

local plugin = Plugin:new("rekuperator-grenton", {
    name = "Rekuperator Grenton",
    version = "1.0.0",
    description = "Rekuperator wentylacyjny na CLU Grenton (Modbus): temperatury, wilgotnosc, filtry, przeplywy i sterowanie"
})

--------------------------------------------------------------------------------
-- STATE
--------------------------------------------------------------------------------

local state = {
    clu = "CLU501000171",
    interval = 60,
    deltaSzyba = 1.0,
    ready = false,
    lastUpdate = 0,
    lastError = nil,

    supplyTemp = nil,
    extractTemp = nil,
    outdoorTemp = nil,
    exhaustTemp = nil,
    panelTemp = nil,
    humidity = nil,
    panelHumidity = nil,
    filter = nil,
    supplyFlow = nil,
    extractFlow = nil,
    heatRecovery = nil,
    on = false,
    mode = nil
}

-- Numery obiektow Modbus rekuperatora na CLU (Object Manager).
local MODBUS = {
    panelTemp = "MOD0800",
    supplyTemp = "MOD1571",
    humidity = "MOD2232",
    filter = "MOD3076",
    power = "MOD3697",
    extractFlow = "MOD5215",
    supplyFlow = "MOD5578",
    mode = "MOD6483",
    outdoorTemp = "MOD6905",
    extractTemp = "MOD8223",
    panelHumidity = "MOD9218"
}

local poller = nil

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

-- Round to one decimal for the temperatures read from the CLU.
local function round1(v)
    if type(v) ~= "number" then return nil end
    return math.floor(v * 10 + 0.5) / 10
end

local function notifySensor(id)
    local s = plugin:get(id)
    if s and s._notify then s:_notify() end
end

local function notifyAll()
    for _, id in ipairs({ "supplyTemp", "extractTemp", "outdoorTemp", "exhaustTemp", "panelTemp",
        "humidity", "panelHumidity", "filter", "supplyFlow", "extractFlow", "heatRecovery",
        "on", "mode", "ready" }) do
        notifySensor(id)
    end
end

--------------------------------------------------------------------------------
-- READ (registry)
--------------------------------------------------------------------------------

-- Read one GATE_MODBUS object from the vCLU registry. Returns nil when the
-- object is missing or has no reading yet.
local function readModbus(name)
    local path = state.clu .. "." .. name
    local ok, obj = pcall(function() return _:get(path) end)
    if not ok or not obj then return nil end
    local ok2, value = pcall(function() return obj:getValue() end)
    if not ok2 then return nil end
    return num(value)
end

-- Write one GATE_MODBUS_NUMBER object. GATE numbers take setValue(), not set().
local function writeModbus(name, value)
    local path = state.clu .. "." .. name
    local ok, obj = pcall(function() return _:get(path) end)
    if not ok or not obj then return false, "no object " .. path end
    local ok2, err = pcall(function() return obj:setValue(value) end)
    if not ok2 then return false, tostring(err) end
    return true, nil
end

--------------------------------------------------------------------------------
-- COMPUTE
--------------------------------------------------------------------------------

local function compute()
    local supplyTemp = round1(readModbus(MODBUS.supplyTemp))
    local extractTemp = round1(readModbus(MODBUS.extractTemp))
    local outdoorTemp = round1(readModbus(MODBUS.outdoorTemp))
    local panelTemp = round1(readModbus(MODBUS.panelTemp))
    local humidity = readModbus(MODBUS.humidity)
    local panelHumidity = readModbus(MODBUS.panelHumidity)
    local filter = readModbus(MODBUS.filter)
    local supplyFlow = readModbus(MODBUS.supplyFlow)
    local extractFlow = readModbus(MODBUS.extractFlow)
    local mode = readModbus(MODBUS.mode)

    if not supplyTemp and not extractTemp and not outdoorTemp then
        state.lastError = "no reading from " .. state.clu
        return false
    end

    state.supplyTemp = supplyTemp
    state.extractTemp = extractTemp
    state.outdoorTemp = outdoorTemp
    state.panelTemp = panelTemp
    state.humidity = humidity
    state.panelHumidity = panelHumidity
    state.filter = filter
    state.supplyFlow = supplyFlow
    state.extractFlow = extractFlow
    state.mode = mode

    -- MOD3697 does not report a value: "running" means the supply fan moves air.
    if supplyFlow and supplyFlow > 0 then
        state.on = true
    elseif supplyFlow then
        state.on = false
    end

    -- Heat recovery: how much of the extract heat the supply keeps.
    -- (supply - outside) / (extract - outside), with a glass correction.
    if supplyTemp and extractTemp and outdoorTemp and (extractTemp - outdoorTemp) > 0.5 then
        local ratio = (supplyTemp - outdoorTemp) / (extractTemp - outdoorTemp)
        ratio = ratio - state.deltaSzyba * 0.01
        if ratio < 0 then ratio = 0 end
        if ratio > 1 then ratio = 1 end
        state.heatRecovery = math.floor(ratio * 100 + 0.5)
    end

    -- Exhaust (wyrzutnia) is not measured: it is the extract minus what the
    -- exchanger gave back to the supply.
    if extractTemp and supplyTemp and outdoorTemp and (extractTemp - outdoorTemp) > 0.5 then
        state.exhaustTemp = round1(extractTemp - (supplyTemp - outdoorTemp))
    end

    state.ready = true
    state.lastUpdate = os.time()
    state.lastError = nil

    plugin:updateObject("rekuperator", {
        ready = true,
        supplyTemp = state.supplyTemp,
        extractTemp = state.extractTemp,
        outdoorTemp = state.outdoorTemp,
        exhaustTemp = state.exhaustTemp,
        panelTemp = state.panelTemp,
        humidity = state.humidity,
        panelHumidity = state.panelHumidity,
        filter = state.filter,
        supplyFlow = state.supplyFlow,
        extractFlow = state.extractFlow,
        heatRecovery = state.heatRecovery,
        on = state.on,
        mode = state.mode,
        lastUpdate = state.lastUpdate
    })

    plugin:emit("rekuperator:updated", {
        supplyTemp = state.supplyTemp,
        outdoorTemp = state.outdoorTemp,
        on = state.on,
        mode = state.mode
    }, { throttle = 60000 })

    notifyAll()
    return true
end

--------------------------------------------------------------------------------
-- INITIALIZATION
--------------------------------------------------------------------------------

plugin:onInit(function(config)
    state.clu = plugin:coerceString(config.clu, "CLU501000171")
    state.interval = plugin:coerceNumber(config.interval, 60)
    state.deltaSzyba = plugin:coerceNumber(config.deltaSzyba, 1.0)

    plugin:log("info", "Initializing rekuperator on " .. state.clu)

    plugin:upsertObject("rekuperator", {
        ready = false,
        supplyTemp = nil,
        extractTemp = nil,
        outdoorTemp = nil,
        exhaustTemp = nil,
        panelTemp = nil,
        humidity = nil,
        panelHumidity = nil,
        filter = nil,
        supplyFlow = nil,
        extractFlow = nil,
        heatRecovery = nil,
        on = false,
        mode = nil,
        lastUpdate = 0
    })

    ---------------------------------------------------------------------------
    -- SENSORS
    ---------------------------------------------------------------------------

    plugin:sensor("supplyTemp", function() return state.ready and state.supplyTemp or nil end)
    plugin:sensor("extractTemp", function() return state.ready and state.extractTemp or nil end)
    plugin:sensor("outdoorTemp", function() return state.ready and state.outdoorTemp or nil end)
    plugin:sensor("exhaustTemp", function() return state.ready and state.exhaustTemp or nil end)
    plugin:sensor("panelTemp", function() return state.ready and state.panelTemp or nil end)
    plugin:sensor("humidity", function() return state.ready and state.humidity or nil end)
    plugin:sensor("panelHumidity", function() return state.ready and state.panelHumidity or nil end)
    plugin:sensor("filter", function() return state.ready and state.filter or nil end)
    plugin:sensor("supplyFlow", function() return state.ready and state.supplyFlow or nil end)
    plugin:sensor("extractFlow", function() return state.ready and state.extractFlow or nil end)
    plugin:sensor("heatRecovery", function() return state.ready and state.heatRecovery or nil end)
    plugin:sensor("on", function() return state.on and 1 or 0 end)
    plugin:sensor("ready", function() return state.ready and 1 or 0 end)

    ---------------------------------------------------------------------------
    -- CONTROLS
    ---------------------------------------------------------------------------

    plugin:control("power",
        function() return state.on and 1 or 0 end,
        function(v)
            local on = v == 1 or v == true or v == "1" or v == "on"
            local ok, err = writeModbus(MODBUS.power, on and 2 or 0)
            if not ok then
                plugin:log("warn", "Power write failed: " .. tostring(err))
                return
            end
            state.on = on
            notifySensor("on")
        end
    )

    plugin:control("mode",
        function() return state.mode end,
        function(v)
            local n = num(v)
            if not n then return end
            if n ~= 2 and n ~= 4 then n = 2 end
            local ok, err = writeModbus(MODBUS.mode, n)
            if not ok then
                plugin:log("warn", "Mode write failed: " .. tostring(err))
                return
            end
            state.mode = n
            notifySensor("mode")
        end
    )

    ---------------------------------------------------------------------------
    -- POLLER
    ---------------------------------------------------------------------------

    poller = plugin:poller("read", {
        interval = state.interval * 1000,
        immediate = true,
        timeout = 5000,
        retry = { maxAttempts = 1 },

        onTick = function(done)
            local ok, err = pcall(compute)
            if not ok then
                done(nil, tostring(err))
                return
            end
            done(nil, nil)
        end,

        onError = function(err)
            state.lastError = tostring(err)
            plugin:log("warn", "Read failed: " .. tostring(err))
            plugin:emit("rekuperator:error", { error = state.lastError })
        end
    })

    poller:start()

    -- First reading a moment after start: the CLU objects need time to report.
    plugin:setTimeout(6000, function()
        if poller then poller:trigger() end
    end)
end)

plugin:onCleanup(function()
    if poller then
        poller:stop()
        poller = nil
    end
    plugin:log("info", "Rekuperator Grenton cleanup")
end)

--------------------------------------------------------------------------------
-- PUBLIC API
--------------------------------------------------------------------------------

function plugin:isReady() return state.ready end
function plugin:getLastError() return state.lastError end
function plugin:getLastUpdate() return state.lastUpdate end
function plugin:getSupplyTemp() return state.supplyTemp end
function plugin:getExtractTemp() return state.extractTemp end
function plugin:getOutdoorTemp() return state.outdoorTemp end
function plugin:getExhaustTemp() return state.exhaustTemp end
function plugin:getHumidity() return state.humidity end
function plugin:getFilter() return state.filter end
function plugin:getHeatRecovery() return state.heatRecovery end
function plugin:isOn() return state.on end
function plugin:getMode() return state.mode end

function plugin:getData()
    return {
        ready = state.ready,
        supplyTemp = state.supplyTemp,
        extractTemp = state.extractTemp,
        outdoorTemp = state.outdoorTemp,
        exhaustTemp = state.exhaustTemp,
        panelTemp = state.panelTemp,
        humidity = state.humidity,
        panelHumidity = state.panelHumidity,
        filter = state.filter,
        supplyFlow = state.supplyFlow,
        extractFlow = state.extractFlow,
        heatRecovery = state.heatRecovery,
        on = state.on,
        mode = state.mode,
        lastUpdate = state.lastUpdate,
        lastError = state.lastError
    }
end

function plugin:setPower(on)
    local obj = plugin:get("power")
    if obj then obj:set(on and 1 or 0) end
end

function plugin:setMode(mode)
    local obj = plugin:get("mode")
    if obj then obj:set(mode) end
end


return plugin
