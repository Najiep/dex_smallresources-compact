DexWorldComponents = DexWorldComponents or {}

local applied = {}

local function playerId()
    return cache and cache.playerId or PlayerId()
end

local function compile(config)
    local output = {}
    local source = config and config.disabledPickups
    if type(source) ~= 'table' then return output end

    for index = 1, #source do
        local name = source[index]
        if type(name) == 'string' and name ~= '' then
            output[joaat(name)] = true
        end
    end

    return output
end

local function reconcile(nextSet)
    local id = playerId()

    for pickupHash in pairs(applied) do
        if not nextSet[pickupHash] then
            ToggleUsePickupsForPlayer(id, pickupHash, true)
            applied[pickupHash] = nil
        end
    end

    for pickupHash in pairs(nextSet) do
        if not applied[pickupHash] then
            ToggleUsePickupsForPlayer(id, pickupHash, false)
            applied[pickupHash] = true
        end
    end
end

local function restore()
    local id = playerId()
    for pickupHash in pairs(applied) do
        ToggleUsePickupsForPlayer(id, pickupHash, true)
    end
    applied = {}
end

DexWorldComponents.world_pickups = {
    Start = function(config)
        reconcile(compile(config or {}))
    end,
    Update = function(config)
        reconcile(compile(config or {}))
    end,
    Stop = function()
        if next(applied) then restore() end
    end
}
