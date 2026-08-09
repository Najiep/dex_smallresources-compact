DexWorldComponents = DexWorldComponents or {}

local serviceMap = {
    { 1, 'policeAutomobile' },
    { 2, 'policeHelicopter' },
    { 3, 'fireDepartment' },
    { 4, 'swatAutomobile' },
    { 5, 'ambulanceDepartment' },
    { 6, 'policeRiders' },
    { 7, 'policeVehicleRequest' },
    { 8, 'policeRoadBlock' },
    { 9, 'policeAutomobileWaitPulledOver' },
    { 10, 'policeAutomobileWaitCruising' },
    { 11, 'gangs' },
    { 12, 'swatHelicopter' },
    { 13, 'policeBoat' },
    { 14, 'armyVehicle' },
    { 15, 'bikerBackup' }
}

local current = nil

local function compile(config)
    local dispatch = config and config.dispatch or {}
    local output = {}
    for index = 1, #serviceMap do
        local entry = serviceMap[index]
        output[entry[1]] = dispatch[entry[2]] == true
    end
    return output
end

local function applyAll(nextState)
    for id = 1, 15 do
        EnableDispatchService(id, nextState[id] == true)
    end
end

local function applyDiff(nextState)
    if not current then
        applyAll(nextState)
        return
    end

    for id = 1, 15 do
        if current[id] ~= nextState[id] then
            EnableDispatchService(id, nextState[id] == true)
        end
    end
end

local function restore()
    for id = 1, 15 do
        EnableDispatchService(id, true)
    end
    current = nil
end

DexWorldComponents.world_services = {
    Start = function(config)
        local nextState = compile(config or {})
        applyAll(nextState)
        current = nextState
    end,
    Update = function(config)
        local nextState = compile(config or {})
        applyDiff(nextState)
        current = nextState
    end,
    Stop = function()
        if current then restore() end
    end
}
