local uiOpen = false
local uiReady = false
local pendingSnapshot = nil

local function syncUiState()
    if not uiReady then
        SetNuiFocus(false, false)
        return
    end

    if uiOpen and pendingSnapshot then
        SetNuiFocus(true, true)
        SendNUIMessage({
            action = 'open',
            snapshot = pendingSnapshot
        })
        return
    end

    SetNuiFocus(false, false)
    SendNUIMessage({ action = 'close' })
end

local function closeUi()
    -- Intentionally idempotent. We always clear focus and send a close state,
    -- even when Lua already believes the UI is closed.
    uiOpen = false
    pendingSnapshot = nil
    SetNuiFocus(false, false)

    if uiReady then
        SendNUIMessage({ action = 'close' })
    end
end

local function openUi()
    ESX.TriggerServerCallback('dex_smallresources:admin:getSnapshot', function(response)
        if not response or not response.ok or not response.snapshot then
            closeUi()
            print('^1[dex_smallresources]^7 You are not authorized to open the module control panel.')
            return
        end

        uiOpen = true
        pendingSnapshot = response.snapshot
        syncUiState()
    end)
end

RegisterCommand(Config.AdminCommand, function()
    if uiOpen then
        closeUi()
    else
        openUi()
    end
end, false)

RegisterNUICallback('nuiReady', function(_, callback)
    uiReady = true
    callback({ ok = true })
    syncUiState()
end)

RegisterNUICallback('close', function(_, callback)
    closeUi()
    callback({ ok = true })
end)

RegisterNUICallback('refresh', function(_, callback)
    ESX.TriggerServerCallback('dex_smallresources:admin:getSnapshot', function(response)
        if response and response.ok and response.snapshot then
            pendingSnapshot = response.snapshot
        end
        callback(response or { ok = false, error = 'no_response' })
    end)
end)

RegisterNUICallback('saveModule', function(payload, callback)
    ESX.TriggerServerCallback('dex_smallresources:admin:saveModule', function(response)
        if response and response.ok and response.snapshot then
            pendingSnapshot = response.snapshot
        end
        callback(response or { ok = false, error = 'no_response' })
    end, payload)
end)

RegisterNetEvent('dex_smallresources:runtime:update', function(snapshot)
    if pendingSnapshot and type(snapshot) == 'table' then
        pendingSnapshot.modules = snapshot
    end

    if uiOpen and uiReady then
        SendNUIMessage({ action = 'runtime', modules = snapshot })
    end
end)

RegisterNetEvent('dex_smallresources:runtime:patch', function(moduleKey, entry)
    if type(moduleKey) ~= 'string' or type(entry) ~= 'table' then return end

    if pendingSnapshot then
        pendingSnapshot.modules = pendingSnapshot.modules or {}
        pendingSnapshot.modules[moduleKey] = entry
    end

    if uiOpen and uiReady then
        SendNUIMessage({ action = 'runtimePatch', moduleKey = moduleKey, entry = entry })
    end
end)

AddEventHandler('onClientResourceStart', function(resourceName)
    if resourceName ~= GetCurrentResourceName() then return end

    -- Never inherit focus or an old fullscreen CEF state after a restart.
    uiOpen = false
    pendingSnapshot = nil
    SetNuiFocus(false, false)
    SendNUIMessage({ action = 'close' })
end)

AddEventHandler('onClientResourceStop', function(resourceName)
    if resourceName ~= GetCurrentResourceName() then return end

    uiOpen = false
    pendingSnapshot = nil
    SetNuiFocus(false, false)
    SendNUIMessage({ action = 'close' })
end)
