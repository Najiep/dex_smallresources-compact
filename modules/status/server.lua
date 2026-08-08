local playerStatusCache = {}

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
    local config = runtimeConfig()
    if config.debug then
        print(('[dex_smallresources:status] ' .. message):format(...))
    end
end

local function isEnabled()
    return DexModuleManager and DexModuleManager.IsEffective('status')
end

local function resolveIdentifier(source, xPlayer)
    xPlayer = xPlayer or ESX.GetPlayerFromId(source)
    if not xPlayer then return nil end
    if type(xPlayer.getIdentifier) == 'function' then return xPlayer.getIdentifier() end
    return xPlayer.identifier
end

local function normalizeStatusPayload(payload)
    if type(payload) ~= 'table' then return nil, 'payload_not_table' end
    local config = runtimeConfig()
    local maxStatuses = math.max(8, tonumber(config.maxStatuses) or 64)

    local encoded = json.encode(payload)
    if #encoded > math.max(4096, tonumber(config.maxPayloadBytes) or 65536) then
        return nil, 'payload_too_large'
    end

    local normalized = {}
    local seen = {}
    local count = 0

    for _, entry in ipairs(payload) do
        if type(entry) == 'table' then
            local name = DexUtils.NormalizeStatusName(entry.name)
            if name and not seen[name] then
                count = count + 1
                if count > maxStatuses then return nil, 'too_many_statuses' end
                seen[name] = true

                local raw
                if entry.val ~= nil then
                    raw = DexUtils.ClampRaw(entry.val)
                elseif entry.percent ~= nil then
                    raw = DexUtils.PercentToRaw(entry.percent)
                else
                    raw = 0
                end

                normalized[#normalized + 1] = {
                    name = name,
                    val = raw,
                    percent = DexUtils.RawToPercent(raw)
                }
            end
        end
    end

    return normalized
end

local function mirrorStateBags(source, payload)
    local config = runtimeConfig()
    if not config.mirrorStateBags then return end

    local player = Player(source)
    if not player or not player.state then return end
    local allowed = { hunger = true, thirst = true, stress = true }
    for _, entry in ipairs(payload) do
        if allowed[entry.name] then
            player.state:set(entry.name, entry.percent, true)
        end
    end
end

local function setXPlayerStatus(source, payload)
    local xPlayer = ESX.GetPlayerFromId(source)
    if xPlayer and type(xPlayer.set) == 'function' then
        xPlayer.set('status', payload)
    end
end

local function loadPlayerStatus(source, xPlayer)
    if not isEnabled() then return end
    source = tonumber(source)
    if not source or source <= 0 then return end

    xPlayer = xPlayer or ESX.GetPlayerFromId(source)
    if not xPlayer then return end

    local identifier = resolveIdentifier(source, xPlayer)
    if not identifier then return end

    local encoded = MySQL.scalar.await('SELECT `status` FROM `users` WHERE `identifier` = ? LIMIT 1', { identifier })
    local decoded = {}
    if encoded and encoded ~= '' then
        local ok, value = pcall(json.decode, encoded)
        if ok and type(value) == 'table' then decoded = value end
    end

    local normalized = normalizeStatusPayload(decoded)
    if not normalized then normalized = {} end

    playerStatusCache[source] = {
        identifier = identifier,
        payload = normalized
    }

    if type(xPlayer.set) == 'function' then xPlayer.set('status', normalized) end
    mirrorStateBags(source, normalized)
    TriggerClientEvent('esx_status:load', source, normalized)
    debugPrint('Loaded %d statuses for source %d', #normalized, source)
end

local function persistPlayer(source)
    source = tonumber(source)
    local cached = source and playerStatusCache[source]
    if not cached then return false end

    local identifier = cached.identifier
    if not identifier then identifier = resolveIdentifier(source) end
    if not identifier then return false end

    MySQL.update.await('UPDATE `users` SET `status` = ? WHERE `identifier` = ?', {
        json.encode(cached.payload or {}),
        identifier
    })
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
    for source in pairs(playerStatusCache) do
        local ok, errorMessage = pcall(persistPlayer, source)
        if not ok then
            print(('^1[dex_smallresources:status]^7 Save failed for %s: %s'):format(source, tostring(errorMessage)))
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
        if isEnabled() then loadPlayerStatus(source, xPlayer) end
    end)
end)

RegisterNetEvent('esx_status:update', function(payload)
    local source = source
    if not isEnabled() then return end

    local normalized, errorCode = normalizeStatusPayload(payload)
    if not normalized then
        debugPrint('Rejected status update from %d: %s', source, tostring(errorCode))
        return
    end

    local cached = playerStatusCache[source]
    if not cached then
        cached = {
            identifier = resolveIdentifier(source),
            payload = normalized
        }
        playerStatusCache[source] = cached
    else
        cached.payload = normalized
    end

    setXPlayerStatus(source, normalized)
    mirrorStateBags(source, normalized)
end)

AddEventHandler('esx_status:getStatus', function(source, statusName, callback)
    source = tonumber(source)
    statusName = DexUtils.NormalizeStatusName(statusName)
    if not source or not statusName or type(callback) ~= 'function' then return end

    local cached = playerStatusCache[source]
    local payload = cached and cached.payload
    if not payload then
        local xPlayer = ESX.GetPlayerFromId(source)
        payload = xPlayer and xPlayer.get and xPlayer.get('status') or nil
    end

    if type(payload) ~= 'table' then return end
    for _, entry in ipairs(payload) do
        if entry.name == statusName then
            callback(entry)
            return
        end
    end
end)

AddEventHandler('esx:playerDropped', function(source)
    local ok, errorMessage = pcall(persistPlayer, source)
    if not ok then
        print(('^1[dex_smallresources:status]^7 Disconnect save failed for %s: %s'):format(source, tostring(errorMessage)))
    end
    playerStatusCache[source] = nil
end)

AddEventHandler('playerDropped', function()
    local source = source
    if playerStatusCache[source] then
        local ok = pcall(persistPlayer, source)
        if not ok then debugPrint('Fallback playerDropped persistence failed for %d', source) end
        playerStatusCache[source] = nil
    end
end)

AddEventHandler('dex_smallresources:server:moduleChanged', function(moduleKey, current, previous)
    if moduleKey ~= 'status' then return end

    if current.effective and (not previous or not previous.effective) then
        loadAllOnlinePlayers()
    elseif not current.effective and previous and previous.effective then
        persistAllOnlinePlayers()
    end
end)

AddEventHandler('onResourceStop', function(resourceName)
    if resourceName ~= GetCurrentResourceName() then return end
    persistAllOnlinePlayers()
end)
