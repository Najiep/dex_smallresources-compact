DexWorldComponents = DexWorldComponents or {}

local peds = 1.0
local scenarioPeds = 1.0
local vehicles = 1.0
local randomVehicles = 1.0
local parkedVehicles = 1.0

local function number(value, fallback)
    value = tonumber(value)
    return value or fallback
end

local function compile(config)
    peds = number(config.peds, 1.0)
    scenarioPeds = number(config.scenarioPeds, 1.0)
    vehicles = number(config.vehicles, 1.0)
    randomVehicles = number(config.randomVehicles, 1.0)
    parkedVehicles = number(config.parkedVehicles, 1.0)
end

local function frame()
    SetPedDensityMultiplierThisFrame(peds)
    SetScenarioPedDensityMultiplierThisFrame(scenarioPeds, scenarioPeds)
    SetVehicleDensityMultiplierThisFrame(vehicles)
    SetRandomVehicleDensityMultiplierThisFrame(randomVehicles)
    SetParkedVehicleDensityMultiplierThisFrame(parkedVehicles)
end

DexWorldComponents.world_density = {
    Start = function(config)
        compile(config or {})
        DexWorldFrame.Register('world_density', frame)
    end,
    Update = function(config)
        compile(config or {})
    end,
    Stop = function()
        DexWorldFrame.Unregister('world_density')
    end
}
