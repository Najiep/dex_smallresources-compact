local uiOpen = false

local function closeUi()
    if not uiOpen then return end
    uiOpen = false
    SetNuiFocus(false, false)
    SendNUIMessage({ action = 'close' })
end

local function openUi()
    ESX.TriggerServerCallback('dex_smallresources:admin:getSnapshot', function(response)
        if not response or not response.ok then
            print('^1[dex_smallresources]^7 You are not authorized to open the module control panel.')
            return
        end

        uiOpen = true
        SetNuiFocus(true, true)
        SendNUIMessage({ action = 'open', snapshot = response.snapshot })
    end)
end

RegisterCommand(Config.AdminCommand, function()
    if uiOpen then closeUi() else openUi() end
end, false)

RegisterNUICallback('close', function(_, callback)
    closeUi()
    callback({ ok = true })
end)

RegisterNUICallback('refresh', function(_, callback)
    ESX.TriggerServerCallback('dex_smallresources:admin:getSnapshot', function(response)
        callback(response or { ok = false, error = 'no_response' })
    end)
end)

RegisterNUICallback('saveModule', function(payload, callback)
    ESX.TriggerServerCallback('dex_smallresources:admin:saveModule', function(response)
        callback(response or { ok = false, error = 'no_response' })
    end, payload)
end)

RegisterNetEvent('dex_smallresources:runtime:update', function(snapshot)
    if uiOpen then
        SendNUIMessage({ action = 'runtime', modules = snapshot })
    end
end)
