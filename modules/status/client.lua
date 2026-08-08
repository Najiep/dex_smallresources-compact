local statusByName = {}
local statusOrder = {}
local originalValues = {}
local loadedPayload = nil
local playerStatusLoaded = false
local generation = 0
local dirty = false
local currentRuntime = nil

local function debugPrint(message, ...)
    if currentRuntime and currentRuntime.config and currentRuntime.config.debug then
        print(('[dex_smallresources:status] ' .. message):format(...))
    end
end

local function isEffective()
    return currentRuntime and currentRuntime.effective == true
end

local function getConfig()
    return currentRuntime and currentRuntime.config or {
        tickInterval = 1000,
        updateInterval = 30000,
        maxStatuses = 64,
        maxPayloadBytes = 65536,
        debug = false
    }
end

local function markDirty()
    dirty = true
end

local function createOrUpdateStatus(name, defaultValue, color, visible, tickCallback)
    name = DexUtils.NormalizeStatusName(name)
    if not name then return nil end

    local existing = statusByName[name]
    if existing then
        if color ~= nil then existing.color = color end
        if type(visible) == 'function' then existing.visible = visible end
        if type(tickCallback) == 'function' then existing.tickCallback = tickCallback end
        return existing
    end

    local initial = originalValues[name]
    if initial == nil then initial = defaultValue end

    local status = DexStatusObject.Create(name, initial or 0, color, visible, tickCallback, markDirty)
    statusByName[name] = status
    statusOrder[#statusOrder + 1] = status
    return status
end

local function buildData(minimal)
    local data = {}
    for index = 1, #statusOrder do
        local status = statusOrder[index]
        local entry = {
            name = status.name,
            val = DexUtils.ClampRaw(status.val),
            percent = status.getPercent()
        }
        if not minimal then
            entry.color = status.color
            local ok, visible = pcall(status.visible, status)
            entry.visible = ok and visible ~= false or false
        end
        data[#data + 1] = entry
    end
    return data
end

function GetStatusData(minimal)
    return buildData(minimal == true)
end

local function applyPayload(payload)
    if type(payload) ~= 'table' then return end
    loadedPayload = payload
    originalValues = {}

    for _, entry in ipairs(payload) do
        if type(entry) == 'table' then
            local name = DexUtils.NormalizeStatusName(entry.name)
            if name then
                local raw = entry.val ~= nil and DexUtils.ClampRaw(entry.val) or DexUtils.PercentToRaw(entry.percent)
                originalValues[name] = raw
                if statusByName[name] then statusByName[name].set(raw) end
            end
        end
    end

    playerStatusLoaded = true
    dirty = false

    if isEffective() then
        TriggerEvent('esx_status:loaded')
    end
end

local function stopThreads()
    generation = generation + 1
end

local function startThreads()
    if not playerStatusLoaded or not isEffective() then return end
    generation = generation + 1
    local myGeneration = generation
    local config = getConfig()

    debugPrint('Starting status threads at generation %d', myGeneration)

    CreateThread(function()
        while myGeneration == generation and isEffective() do
            local data = {}
            for index = 1, #statusOrder do
                local status = statusOrder[index]
                local ok, errorMessage = pcall(status.onTick)
                if not ok then
                    print(('^1[dex_smallresources:status]^7 Tick failed for %s: %s'):format(status.name, tostring(errorMessage)))
                end
                data[#data + 1] = {
                    name = status.name,
                    val = DexUtils.ClampRaw(status.val),
                    percent = status.getPercent()
                }
            end
            TriggerEvent('esx_status:onTick', data)
            Wait(math.max(250, tonumber(config.tickInterval) or 1000))
        end
    end)

    CreateThread(function()
        while myGeneration == generation and isEffective() do
            Wait(math.max(5000, tonumber(config.updateInterval) or 30000))
            if myGeneration ~= generation or not isEffective() then break end
            if ESX.PlayerLoaded then
                TriggerServerEvent('esx_status:update', buildData(true))
                dirty = false
            end
        end
    end)
end

local function activate()
    if not playerStatusLoaded then return end
    TriggerEvent('esx_status:loaded')
    startThreads()
end

AddEventHandler('esx_status:registerStatus', function(name, defaultValue, color, visible, tickCallback)
    createOrUpdateStatus(name, defaultValue, color, visible, tickCallback)
end)

AddEventHandler('esx_status:unregisterStatus', function(name)
    name = DexUtils.NormalizeStatusName(name)
    local status = name and statusByName[name]
    if not status then return end

    for index = #statusOrder, 1, -1 do
        if statusOrder[index] == status then
            table.remove(statusOrder, index)
            break
        end
    end
    statusByName[name] = nil
    dirty = true
end)

RegisterNetEvent('esx_status:load', function(payload)
    while not ESX.PlayerLoaded do Wait(0) end
    applyPayload(payload)
    if isEffective() then startThreads() end
end)

RegisterNetEvent('esx_status:set', function(name, value)
    if not isEffective() then return end
    name = DexUtils.NormalizeStatusName(name)
    local status = name and statusByName[name]
    if status then status.set(value) end
end)

RegisterNetEvent('esx_status:add', function(name, value)
    if not isEffective() then return end
    name = DexUtils.NormalizeStatusName(name)
    local status = name and statusByName[name]
    if status then status.add(value) end
end)

RegisterNetEvent('esx_status:remove', function(name, value)
    if not isEffective() then return end
    name = DexUtils.NormalizeStatusName(name)
    local status = name and statusByName[name]
    if status then status.remove(value) end
end)

AddEventHandler('esx_status:getStatus', function(name, callback)
    name = DexUtils.NormalizeStatusName(name)
    if type(callback) == 'function' then callback(name and statusByName[name] or nil) end
end)

AddEventHandler('esx_status:getAllStatus', function(callback)
    if type(callback) == 'function' then callback(statusOrder) end
end)

-- This replacement intentionally ships no gameplay HUD. Keep the event as a no-op for compatibility.
AddEventHandler('esx_status:setDisplay', function(_) end)

RegisterNetEvent('esx:onPlayerLogout', function()
    stopThreads()
    statusByName = {}
    statusOrder = {}
    originalValues = {}
    loadedPayload = nil
    playerStatusLoaded = false
    dirty = false
end)

DexRuntime.Register('status', function(current, previous)
    currentRuntime = current
    stopThreads()

    if current and current.effective then
        if playerStatusLoaded then
            activate()
        elseif loadedPayload then
            applyPayload(loadedPayload)
            startThreads()
        end
    else
        debugPrint('Status processing disabled')
    end
end)
