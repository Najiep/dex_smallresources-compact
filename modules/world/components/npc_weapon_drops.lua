DexWorldComponents = DexWorldComponents or {}

local current = nil
local moduleActive = false
local generation = 0
local cursor = 1
local touched = {}
local touchedList = {}
local cleanupPasses = 0

local function normalize(config)
    config = config or {}
    return {
        allowDrops = config.allowDrops == true,
        scanInterval = math.max(1000, math.min(30000, math.floor((tonumber(config.scanInterval) or 4000) + 0.5))),
        maxPedsPerPass = math.max(16, math.min(512, math.floor((tonumber(config.maxPedsPerPass) or 128) + 0.5)))
    }
end

local function rememberPed(ped)
    if not ped or ped == 0 or not DoesEntityExist(ped) or IsPedAPlayer(ped) then return end

    local model = GetEntityModel(ped)
    if touched[ped] == model then return end

    SetPedDropsWeaponsWhenDead(ped, false)

    if touched[ped] == nil then
        touchedList[#touchedList + 1] = ped
    end
    touched[ped] = model
end

local function pruneTouched()
    local nextTouched = {}
    local nextList = {}

    for index = 1, #touchedList do
        local ped = touchedList[index]
        local model = touched[ped]
        if model
            and DoesEntityExist(ped)
            and not IsPedAPlayer(ped)
            and GetEntityModel(ped) == model
        then
            nextTouched[ped] = model
            nextList[#nextList + 1] = ped
        end
    end

    touched = nextTouched
    touchedList = nextList
end

local function restoreTouched()
    for index = 1, #touchedList do
        local ped = touchedList[index]
        local model = touched[ped]
        if model
            and DoesEntityExist(ped)
            and not IsPedAPlayer(ped)
            and GetEntityModel(ped) == model
        then
            SetPedDropsWeaponsWhenDead(ped, true)
        end
    end

    touched = {}
    touchedList = {}
    cleanupPasses = 0
    cursor = 1
end

local function scanPass()
    local peds = GetGamePool('CPed')
    local count = type(peds) == 'table' and #peds or 0
    if count == 0 then
        cursor = 1
        return
    end

    if cursor > count then cursor = 1 end

    local inspectCount = math.min(current.maxPedsPerPass, count)
    local startIndex = cursor

    for offset = 0, inspectCount - 1 do
        local index = startIndex + offset
        if index > count then index = index - count end
        rememberPed(peds[index])
    end

    cursor = ((startIndex + inspectCount - 1) % count) + 1

    cleanupPasses = cleanupPasses + 1
    if cleanupPasses >= 12 then
        cleanupPasses = 0
        pruneTouched()
    end
end

local function stopWorker()
    generation = generation + 1
end

local function startWorker()
    stopWorker()
    if not moduleActive or not current or current.allowDrops then return end

    local token = generation
    CreateThread(function()
        while token == generation and moduleActive and current and not current.allowDrops do
            local ok, errorMessage = pcall(scanPass)
            if not ok then
                print(('^1[dex_smallresources]^7 NPC weapon-drop scan failed: %s'):format(tostring(errorMessage)))
            end

            local state = current
            if not state then break end
            Wait(state.scanInterval)
        end
    end)
end

DexWorldComponents.world_npc_weapon_drops = {
    Start = function(config)
        moduleActive = true
        current = normalize(config)

        if current.allowDrops then
            restoreTouched()
        else
            startWorker()
        end
    end,
    Update = function(config)
        local previous = current
        current = normalize(config)

        if current.allowDrops then
            stopWorker()
            if next(touched) then restoreTouched() end
            return
        end

        if not previous
            or previous.allowDrops ~= current.allowDrops
            or previous.scanInterval ~= current.scanInterval
            or previous.maxPedsPerPass ~= current.maxPedsPerPass
        then
            startWorker()
        end
    end,
    Stop = function()
        if not moduleActive and not current then return end

        moduleActive = false
        stopWorker()
        current = nil
        if next(touched) then restoreTouched() end
    end
}
