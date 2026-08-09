DexWorldComponents = DexWorldComponents or {}

local GTA_DEFAULT_MAX_WANTED_LEVEL = 5
local current = nil
local generation = 0

local function playerId()
    return cache and cache.playerId or PlayerId()
end

local function normalize(config)
    config = config or {}
    return {
        maxWantedLevel = math.max(0, math.min(5, math.floor((tonumber(config.maxWantedLevel) or 0) + 0.5))),
        clearWantedOnEnable = config.clearWantedOnEnable == true,
        enforceLimit = config.enforceLimit ~= false,
        enforcementInterval = math.max(500, math.min(30000, math.floor((tonumber(config.enforcementInterval) or 2500) + 0.5)))
    }
end

local function clampCurrentWanted(maxWantedLevel)
    local id = playerId()
    if GetPlayerWantedLevel(id) <= maxWantedLevel then return end

    SetPlayerWantedLevel(id, maxWantedLevel, false)
    SetPlayerWantedLevelNow(id, false)
end

local function applyLimit(state, clearCurrent)
    SetMaxWantedLevel(state.maxWantedLevel)

    if clearCurrent then
        ClearPlayerWantedLevel(playerId())
        return
    end

    clampCurrentWanted(state.maxWantedLevel)
end

local function stopWorker()
    generation = generation + 1
end

local function startWorker()
    stopWorker()
    if not current or not current.enforceLimit then return end

    local token = generation
    CreateThread(function()
        while token == generation and current and current.enforceLimit do
            local state = current
            Wait(state.enforcementInterval)

            if token ~= generation or not current or not current.enforceLimit then break end
            state = current

            -- Re-assert the configured cap at a slow interval so another resource
            -- cannot permanently replace Dex ownership while this module is active.
            SetMaxWantedLevel(state.maxWantedLevel)
            clampCurrentWanted(state.maxWantedLevel)
        end
    end)
end

DexWorldComponents.world_wanted = {
    Start = function(config)
        current = normalize(config)
        applyLimit(current, current.clearWantedOnEnable)
        startWorker()
    end,
    Update = function(config)
        local previous = current
        local nextState = normalize(config)
        current = nextState

        if not previous or previous.maxWantedLevel ~= nextState.maxWantedLevel then
            applyLimit(nextState, false)
        end

        local workerChanged = not previous
            or previous.enforceLimit ~= nextState.enforceLimit
            or previous.enforcementInterval ~= nextState.enforcementInterval

        if workerChanged then
            startWorker()
        elseif nextState.enforceLimit then
            clampCurrentWanted(nextState.maxWantedLevel)
        end
    end,
    Stop = function()
        if not current then return end

        stopWorker()
        current = nil
        SetMaxWantedLevel(GTA_DEFAULT_MAX_WANTED_LEVEL)
    end
}
