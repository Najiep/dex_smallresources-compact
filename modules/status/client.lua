-- ESX Status compatibility core with explicit Dex ownership for hunger/thirst.
-- Public scripts keep using the normal esx_status:* events; Dex only owns built-in
-- need registration/decay so esx_basicneeds item events do not create duplicate decay.
local OriginalStatus, Status = {}, {}
local statusByName = {}
local currentRuntime = nil
local generation = 0
local sessionActive = false
local freshLoadPending = false
local resetRegistryOnActivation = false

DexStatusCore = DexStatusCore or {}

local NEEDS = {
    hunger = { color = '#CFAD0F' },
    thirst = { color = '#0C98F1' }
}

local function noop() end
local function alwaysVisible() return true end

local function getConfig()
    return currentRuntime and currentRuntime.config or {
        tickInterval = 1000,
        updateInterval = 30000,
        needs = {
            hunger = { enabled = true, defaultPercent = 100, decayPercent = 1 },
            thirst = { enabled = true, defaultPercent = 100, decayPercent = 1 },
            decay = { enabled = true, intervalSeconds = 60 }
        },
        debug = false
    }
end

local function debugPrint(message, ...)
    local config = getConfig()
    if config.debug then
        print(('[dex_smallresources:status] ' .. message):format(...))
    end
end

local function needsEnabled()
    return currentRuntime and currentRuntime.effective == true
end

local function resetRegistry()
    Status = {}
    statusByName = {}
end

local function getPersistedValue(name)
    for index = 1, #OriginalStatus do
        local entry = OriginalStatus[index]
        if type(entry) == 'table' and entry.name == name and tonumber(entry.val) then
            return DexUtils.ClampRaw(entry.val)
        end
    end
    return nil
end

local function removeFromOrder(name)
    for index = #Status, 1, -1 do
        if Status[index].name == name then
            table.remove(Status, index)
            break
        end
    end
end

local function registerInternal(name, defaultValue, color, visible, tickCallback, owner)
    if type(name) ~= 'string' or name == '' then return nil end

    local existing = statusByName[name]
    if existing then
        if color ~= nil then existing.color = color end
        if type(visible) == 'function' then existing.visible = visible end

        -- Hunger/thirst are explicitly Dex-owned. esx_basicneeds still registers
        -- them normally, but its tick callback is intentionally not attached;
        -- otherwise BasicNeeds + Dex decay would remove needs twice.
        if existing._dexOwner ~= 'needs' and type(tickCallback) == 'function' then
            existing.tickCallback = tickCallback
        elseif existing._dexOwner == 'needs' and type(tickCallback) == 'function' then
            debugPrint('Ignored duplicate tick callback for Dex-owned status %s', name)
        end

        return existing
    end

    local initial = tonumber(defaultValue) or 0
    local persisted = getPersistedValue(name)
    if persisted ~= nil then initial = persisted end

    local status = CreateStatus(
        name,
        DexUtils.ClampRaw(initial),
        color or '#FFFFFF',
        type(visible) == 'function' and visible or alwaysVisible,
        type(tickCallback) == 'function' and tickCallback or noop
    )

    status._dexOwner = owner
    statusByName[name] = status
    Status[#Status + 1] = status

    debugPrint('Registered %s owner=%s value=%s (%.2f%%)', name, tostring(owner or 'external'), tostring(status.val), status.getPercent())
    return status
end

local function ensureNeedStatuses()
    local config = getConfig()
    local needs = config.needs or {}
    local hunger = needs.hunger or {}
    local thirst = needs.thirst or {}

    registerInternal(
        'hunger',
        DexUtils.PercentToRaw(tonumber(hunger.defaultPercent) or 100),
        NEEDS.hunger.color,
        alwaysVisible,
        noop,
        'needs'
    )

    registerInternal(
        'thirst',
        DexUtils.PercentToRaw(tonumber(thirst.defaultPercent) or 100),
        NEEDS.thirst.color,
        alwaysVisible,
        noop,
        'needs'
    )
end

function GetStatusData(minimal)
    local data = {}

    for index = 1, #Status do
        local status = Status[index]
        local value = DexUtils.ClampRaw(status.val)
        local entry = {
            name = status.name,
            val = value,
            percent = (value / Config.StatusMax) * 100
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

function DexStatusCore.Get(name)
    return statusByName[name]
end

function DexStatusCore.GetAll()
    return Status
end

function DexStatusCore.IsActive()
    return sessionActive
end

function DexStatusCore.IsNeedsEnabled()
    return needsEnabled()
end

function DexStatusCore.GetConfig()
    return getConfig()
end

-- Publish a one-shot compatibility snapshot without changing the persisted/runtime
-- status values. This is used when a module is disabled so HUDs that cache
-- esx_status:onTick data immediately receive zero instead of keeping the last value.
-- hunger/thirst use a microscopic non-zero percent only in the event payload to avoid
-- triggering esx_basicneeds' exact `percent == 0` health-damage listener during a
-- module shutdown. The raw value is still 0 and HUD mirrors round the percent to 0.
function DexStatusCore.PublishSnapshot(overrides, suppressNeedDamage)
    overrides = type(overrides) == 'table' and overrides or {}

    local data = {}
    for index = 1, #Status do
        local status = Status[index]
        local value = overrides[status.name]
        if value == nil then value = status.val end
        value = DexUtils.ClampRaw(tonumber(value) or 0)

        local percent = (value / Config.StatusMax) * 100
        if suppressNeedDamage and value == 0 and (status.name == 'hunger' or status.name == 'thirst') then
            percent = 0.0001
        end

        data[#data + 1] = {
            name = status.name,
            val = value,
            percent = percent
        }
    end

    TriggerEvent('esx_status:onTick', data)
    return data
end

local function getTickPayload(name, value)
    -- The Status & Needs toggle only controls hunger/thirst gameplay. The shared
    -- esx_status core remains active so Stress and third-party statuses are independent.
    if (name == 'hunger' or name == 'thirst') and not needsEnabled() then
        -- Keep the real status value in memory/DB, but publish a runtime zero to HUDs.
        -- A microscopic percent avoids official esx_basicneeds interpreting the
        -- administrative OFF state as starvation/dehydration damage.
        return 0, 0.0001
    end

    local percent = (value / Config.StatusMax) * 100
    if percent > 0 or (name ~= 'hunger' and name ~= 'thirst') then
        return value, percent
    end

    -- Official esx_basicneeds applies its own health damage when onTick.percent == 0.
    -- When the admin explicitly chooses Dex as the damage owner, keep the actual
    -- status at raw 0 but emit a microscopic compatibility marker so BasicNeeds does
    -- not also damage the player. HUD mirrors round this value back to 0%.
    local config = getConfig()
    local damage = config.damage or {}
    local basicNeedsState = GetResourceState('esx_basicneeds')
    if damage.owner == 'dex' and (basicNeedsState == 'started' or basicNeedsState == 'starting') then
        return value, 0.0001
    end

    return value, percent
end

local function stopThreads()
    generation = generation + 1
end

local function startThreads()
    if not sessionActive then return end

    generation = generation + 1
    local token = generation
    local config = getConfig()
    local tickInterval = math.max(250, math.floor(tonumber(config.tickInterval) or 1000))
    local updateInterval = math.max(5000, math.floor(tonumber(config.updateInterval) or 30000))

    debugPrint('Starting status loops generation=%d tick=%dms sync=%dms', token, tickInterval, updateInterval)

    CreateThread(function()
        while token == generation and sessionActive and ESX.PlayerLoaded do
            local data = {}

            for index = 1, #Status do
                local status = Status[index]
                local ok, errorMessage = pcall(status.onTick)
                if not ok then
                    print(('^1[dex_smallresources:status]^7 Tick callback failed for %s: %s'):format(tostring(status.name), tostring(errorMessage)))
                end

                local value = DexUtils.ClampRaw(status.val)
                if status.val ~= value then status.val = value end
                local displayValue, displayPercent = getTickPayload(status.name, value)
                data[#data + 1] = {
                    name = status.name,
                    val = displayValue,
                    percent = displayPercent
                }
            end

            TriggerEvent('esx_status:onTick', data)
            Wait(tickInterval)
        end
    end)

    CreateThread(function()
        while token == generation and sessionActive do
            Wait(updateInterval)
            if token ~= generation or not sessionActive then break end
            if ESX.PlayerLoaded then
                TriggerServerEvent('esx_status:update', GetStatusData(true))
            end
        end
    end)
end

local function activateFreshLoad()
    if not freshLoadPending or not ESX.PlayerLoaded then return end

    stopThreads()

    if resetRegistryOnActivation then
        resetRegistry()
        resetRegistryOnActivation = false
    end

    freshLoadPending = false
    sessionActive = true

    -- Built-in needs exist BEFORE esx_status:loaded. This makes BasicNeeds'
    -- registration idempotent and keeps Dex as the only decay owner.
    ensureNeedStatuses()

    debugPrint('Activating status session with %d persisted entries', #OriginalStatus)
    TriggerEvent('esx_status:loaded')
    TriggerEvent('dex_smallresources:status:sessionStarted')
    startThreads()
end

AddEventHandler('esx_status:registerStatus', function(name, defaultValue, color, visible, tickCallback)
    if not sessionActive then return end

    if name == 'hunger' or name == 'thirst' then
        ensureNeedStatuses()
        registerInternal(name, defaultValue, color, visible, tickCallback, 'needs')
        return
    end

    registerInternal(name, defaultValue, color, visible, tickCallback, 'external')
end)

AddEventHandler('esx_status:unregisterStatus', function(name)
    if name == 'hunger' or name == 'thirst' then
        debugPrint('Ignored unregister request for Dex-owned status %s', tostring(name))
        return
    end

    if statusByName[name] then
        removeFromOrder(name)
        statusByName[name] = nil
        debugPrint('Unregistered %s', tostring(name))
    end
end)

RegisterNetEvent('esx:onPlayerLogout', function()
    stopThreads()
    TriggerEvent('dex_smallresources:status:sessionStopped')
    OriginalStatus = {}
    resetRegistry()
    sessionActive = false
    freshLoadPending = false
    resetRegistryOnActivation = false
end)

RegisterNetEvent('esx_status:load', function(status)
    while not ESX.PlayerLoaded do Wait(0) end

    if sessionActive then
        stopThreads()
        TriggerEvent('dex_smallresources:status:sessionStopped')
        sessionActive = false
    end

    OriginalStatus = type(status) == 'table' and status or {}
    resetRegistryOnActivation = true
    freshLoadPending = true

    debugPrint('Received esx_status:load with %d persisted entries', #OriginalStatus)
    activateFreshLoad()
end)

RegisterNetEvent('esx_status:set', function(name, value)
    if not sessionActive then return end
    if (name == 'hunger' or name == 'thirst') and not needsEnabled() then return end

    local status = statusByName[name]
    local amount = tonumber(value)
    if not status or amount == nil then
        debugPrint('set ignored for unregistered/invalid status %s', tostring(name))
        return
    end

    local before = status.val
    status.set(DexUtils.ClampRaw(amount))
    debugPrint('set %s: %s -> %s', tostring(name), tostring(before), tostring(status.val))
end)

RegisterNetEvent('esx_status:add', function(name, value)
    if not sessionActive then return end
    if (name == 'hunger' or name == 'thirst') and not needsEnabled() then return end

    local status = statusByName[name]
    local amount = tonumber(value)
    if not status or amount == nil then
        debugPrint('add ignored for unregistered/invalid status %s', tostring(name))
        return
    end

    local before = status.val
    status.add(amount)
    status.val = DexUtils.ClampRaw(status.val)
    debugPrint('add %s %s: %s -> %s', tostring(name), tostring(amount), tostring(before), tostring(status.val))
end)

RegisterNetEvent('esx_status:remove', function(name, value)
    if not sessionActive then return end
    if (name == 'hunger' or name == 'thirst') and not needsEnabled() then return end

    local status = statusByName[name]
    local amount = tonumber(value)
    if not status or amount == nil then
        debugPrint('remove ignored for unregistered/invalid status %s', tostring(name))
        return
    end

    local before = status.val
    status.remove(amount)
    status.val = DexUtils.ClampRaw(status.val)
    debugPrint('remove %s %s: %s -> %s', tostring(name), tostring(amount), tostring(before), tostring(status.val))
end)

AddEventHandler('esx_status:getStatus', function(name, callback)
    if type(callback) ~= 'function' then return end
    local status = statusByName[name]
    if status then callback(status) end
end)

AddEventHandler('esx_status:getAllStatus', function(callback)
    if type(callback) == 'function' then callback(Status) end
end)

-- Dex ships no gameplay status HUD. The public event remains available for compatibility.
AddEventHandler('esx_status:setDisplay', function(_) end)

DexRuntime.Register('status', function(current, previous)
    local wasEffective = previous and previous.effective == true or false
    local isNowEffective = current and current.effective == true or false
    currentRuntime = current

    -- Status & Needs is now a gameplay subsystem switch, NOT the shared esx_status
    -- infrastructure switch. Stress and third-party statuses keep ticking independently.
    if sessionActive then
        stopThreads()
        startThreads()
    end

    if wasEffective and not isNowEffective and sessionActive then
        -- Zero only the needs presentation. Stress keeps its current value/runtime.
        DexStatusCore.PublishSnapshot({
            hunger = 0,
            thirst = 0
        }, true)
        debugPrint('Status & Needs disabled; hunger/thirst published as 0 while shared status core remains active')
    elseif (not wasEffective) and isNowEffective and sessionActive then
        -- Restore the preserved hunger/thirst values immediately for HUDs.
        DexStatusCore.PublishSnapshot({}, false)
        debugPrint('Status & Needs enabled; restored preserved hunger/thirst runtime values')
    elseif previous and previous.revision ~= current.revision then
        debugPrint('Status configuration live-reloaded without restarting the shared status session')
    end

    -- If the runtime snapshot arrived before esx_status:load, the later load event
    -- activates the shared session. If load already arrived, this is a no-op.
    activateFreshLoad()
end)
