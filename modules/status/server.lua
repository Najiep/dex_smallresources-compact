-- Server behavior stays intentionally close to upstream ESX Status:
-- users.status -> xPlayer.status -> esx_status:load/update -> users.status.
-- Dex adds only bounded payload validation, module lifecycle and optional state-bag mirrors.
local lastKnownStatus = {}

local function getXPlayer(source)
    if ESX.Player then
        local player = ESX.Player(source)
        if player then return player end
    end
    return ESX.GetPlayerFromId(source)
end

local function runtimeConfig()
    local runtime = DexModuleManager and DexModuleManager.Get('status')
    return runtime and runtime.config or {
        maxStatuses = 64,
        maxPayloadBytes = 65536,
        mirrorStateBags = true,
        debug = false
    }
end

local function debugPrint(message, ...)
    if runtimeConfig().debug then
        print(('[dex_smallresources:status] ' .. message):format(...))
    end
end

local function getIdentifier(xPlayer)
    if not xPlayer then return nil end
    if type(xPlayer.getIdentifier) == 'function' then
        return xPlayer.getIdentifier()
    end
    return xPlayer.identifier
end

local function validateStatusName(name)
    if type(name) ~= 'string' then return nil end
    if name == '' or #name > 64 then return nil end
    return name
end

local function normalizeStatusPayload(payload)
    if type(payload) ~= 'table' then return nil, 'payload_not_table' end

    local config = runtimeConfig()
    local maxStatuses = math.max(8, math.floor(tonumber(config.maxStatuses) or 64))

    local ok, encoded = pcall(json.encode, payload)
    if not ok then return nil, 'payload_not_encodable' end
    if #encoded > math.max(4096, math.floor(tonumber(config.maxPayloadBytes) or 65536)) then
        return nil, 'payload_too_large'
    end

    local normalized = {}
    local count = 0

    -- Preserve upstream ordering and duplicate semantics. Validation must not silently
    -- turn the public status array into a keyed/deduplicated Dex data model.
    for _, entry in ipairs(payload) do
        if type(entry) == 'table' then
            local name = validateStatusName(entry.name)
            local value = tonumber(entry.val)

            if name and value then
                count = count + 1
                if count > maxStatuses then return nil, 'too_many_statuses' end

                value = math.floor(DexUtils.Clamp(value, 0, Config.StatusMax) + 0.5)
                normalized[#normalized + 1] = {
                    name = name,
                    val = value,
                    percent = (value / Config.StatusMax) * 100
                }
            end
        end
    end

    return normalized
end

local function mirrorStateBags(source, payload)
    local player = Player(source)
    if not player or not player.state then return end

    local statusRuntime = DexModuleManager and DexModuleManager.Get('status') or nil
    local stressRuntime = DexModuleManager and DexModuleManager.Get('stress') or nil
    local needsMirror = statusRuntime
        and statusRuntime.effective == true
        and statusRuntime.config
        and statusRuntime.config.mirrorStateBags == true
    local stressMirror = stressRuntime
        and stressRuntime.effective == true
        and stressRuntime.config
        and stressRuntime.config.mirrorStateBag == true

    local sawHunger, sawThirst, sawStress = false, false, false
    for _, entry in ipairs(payload) do
        if entry.name == 'hunger' then
            sawHunger = true
            player.state:set('hunger', needsMirror and math.floor(DexUtils.Clamp(entry.percent, 0, 100) + 0.5) or 0, true)
        elseif entry.name == 'thirst' then
            sawThirst = true
            player.state:set('thirst', needsMirror and math.floor(DexUtils.Clamp(entry.percent, 0, 100) + 0.5) or 0, true)
        elseif entry.name == 'stress' then
            sawStress = true
            player.state:set('stress', stressMirror and math.floor(DexUtils.Clamp(entry.percent, 0, 100) + 0.5) or 0, true)
        end
    end

    if not sawHunger or not needsMirror then player.state:set('hunger', 0, true) end
    if not sawThirst or not needsMirror then player.state:set('thirst', 0, true) end
    if not sawStress or not stressMirror then player.state:set('stress', 0, true) end
end

local function loadPlayerStatus(source, xPlayer)
    source = tonumber(source)
    if not source or source <= 0 then return end

    xPlayer = xPlayer or getXPlayer(source)
    if not xPlayer then return end

    local identifier = getIdentifier(xPlayer)
    if not identifier then return end

    local encoded = MySQL.scalar.await(
        'SELECT `status` FROM `users` WHERE `identifier` = ? LIMIT 1',
        { identifier }
    )

    local decoded = {}
    if type(encoded) == 'string' and encoded ~= '' then
        local decodeOk, value = pcall(json.decode, encoded)
        if decodeOk and type(value) == 'table' then decoded = value end
    end

    local normalized, errorCode = normalizeStatusPayload(decoded)
    if not normalized then
        debugPrint('Invalid stored status for %d (%s); starting with an empty status array', source, tostring(errorCode))
        normalized = {}
    end

    xPlayer.set('status', normalized)
    lastKnownStatus[source] = {
        identifier = identifier,
        payload = DexUtils.DeepCopy(normalized)
    }

    mirrorStateBags(source, normalized)
    TriggerClientEvent('esx_status:load', source, normalized)
    debugPrint('Loaded %d persisted statuses for source %d', #normalized, source)
end

local function persistPlayer(source, xPlayer)
    source = tonumber(source)
    if not source then return false end

    xPlayer = xPlayer or getXPlayer(source)
    local identifier = getIdentifier(xPlayer)
    local status = xPlayer and type(xPlayer.get) == 'function' and xPlayer.get('status') or nil

    local cached = lastKnownStatus[source]
    if not identifier and cached then identifier = cached.identifier end
    if type(status) ~= 'table' and cached then status = cached.payload end

    if not identifier or type(status) ~= 'table' then return false end

    MySQL.update.await(
        'UPDATE `users` SET `status` = ? WHERE `identifier` = ?',
        { json.encode(status), identifier }
    )

    return true
end

local function loadAllOnlinePlayers()
    local players = ESX.GetExtendedPlayers and ESX.GetExtendedPlayers() or {}
    for _, xPlayer in pairs(players) do
        local source = xPlayer.source
        CreateThread(function()
            loadPlayerStatus(source, xPlayer)
        end)
    end
end

local function persistAllOnlinePlayers()
    local players = ESX.GetExtendedPlayers and ESX.GetExtendedPlayers() or {}
    local seen = {}

    for _, xPlayer in pairs(players) do
        local source = tonumber(xPlayer.source)
        if source then
            seen[source] = true
            local ok, errorMessage = pcall(persistPlayer, source, xPlayer)
            if not ok then
                print(('^1[dex_smallresources:status]^7 Save failed for %s: %s'):format(source, tostring(errorMessage)))
            end
        end
    end

    for source in pairs(lastKnownStatus) do
        if not seen[source] then
            pcall(persistPlayer, source)
        end
    end
end

local function refreshRuntimeMirrors()
    for source, cached in pairs(lastKnownStatus) do
        if GetPlayerPing(source) > 0 and cached and type(cached.payload) == 'table' then
            mirrorStateBags(source, cached.payload)
        end
    end
end

AddEventHandler('esx:playerLoaded', function(source, xPlayer)
    CreateThread(function()
        local tries = 0
        while (not DexModuleManager or not DexModuleManager.IsReady()) and tries < 100 do
            tries = tries + 1
            Wait(100)
        end

        loadPlayerStatus(source, xPlayer)
    end)
end)

RegisterNetEvent('esx_status:update', function(status)
    local source = source
    local normalized, errorCode = normalizeStatusPayload(status)
    if not normalized then
        debugPrint('Rejected status update from %d: %s', source, tostring(errorCode))
        return
    end

    local xPlayer = getXPlayer(source)
    if not xPlayer then return end

    xPlayer.set('status', normalized)
    lastKnownStatus[source] = {
        identifier = getIdentifier(xPlayer),
        payload = DexUtils.DeepCopy(normalized)
    }

    mirrorStateBags(source, normalized)
end)

-- Preserve the upstream server-side API signature and callback behavior.
AddEventHandler('esx_status:getStatus', function(source, statusName, callback)
    if type(callback) ~= 'function' then return end

    local xPlayer = getXPlayer(source)
    if not xPlayer or type(xPlayer.get) ~= 'function' then return end

    local status = xPlayer.get('status') or {}
    for index = 1, #status do
        if status[index].name == statusName then
            callback(status[index])
            return
        end
    end
end)

AddEventHandler('esx:playerDropped', function(source)
    local ok, errorMessage = pcall(persistPlayer, source)
    if not ok then
        print(('^1[dex_smallresources:status]^7 Disconnect save failed for %s: %s'):format(tostring(source), tostring(errorMessage)))
    end
    lastKnownStatus[source] = nil
end)

-- Fallback for environments where the ESX wrapper event is not observed.
AddEventHandler('playerDropped', function()
    local source = source
    if lastKnownStatus[source] then
        pcall(persistPlayer, source)
        lastKnownStatus[source] = nil
    end
end)

AddEventHandler('dex_smallresources:server:moduleChanged', function(moduleKey, current, previous)
    if moduleKey ~= 'status' and moduleKey ~= 'stress' then return end

    -- The shared esx_status persistence core is infrastructure and remains active
    -- regardless of the Status & Needs gameplay toggle. On initial runtime build,
    -- load any players already online (important for resource restarts).
    if moduleKey == 'status' and not previous then
        loadAllOnlinePlayers()
    end

    -- Keep replicated HUD mirrors independent and immediate on either toggle.
    -- Status changes can only zero/restore hunger+thirst; Stress changes can only
    -- zero/restore stress. The mirror function enforces that ownership split.
    refreshRuntimeMirrors()
end)

AddEventHandler('onResourceStop', function(resourceName)
    if resourceName == GetCurrentResourceName() then
        persistAllOnlinePlayers()
    end
end)
