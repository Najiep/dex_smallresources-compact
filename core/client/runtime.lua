DexRuntime = DexRuntime or {}

local modules = {}
local listeners = {}

local function notify(moduleKey, current, previous)
    local moduleListeners = listeners[moduleKey]
    if not moduleListeners then return end
    for _, callback in ipairs(moduleListeners) do
        local ok, errorMessage = pcall(callback, current, previous)
        if not ok then
            print(('^1[dex_smallresources]^7 Runtime listener failed for %s: %s'):format(moduleKey, tostring(errorMessage)))
        end
    end
end

function DexRuntime.Get(moduleKey)
    return modules[moduleKey]
end

function DexRuntime.IsEffective(moduleKey)
    return modules[moduleKey] and modules[moduleKey].effective == true or false
end

function DexRuntime.Register(moduleKey, callback)
    listeners[moduleKey] = listeners[moduleKey] or {}
    listeners[moduleKey][#listeners[moduleKey] + 1] = callback
    if modules[moduleKey] then callback(modules[moduleKey], nil) end
end

RegisterNetEvent('dex_smallresources:runtime:update', function(snapshot)
    if type(snapshot) ~= 'table' then return end
    local previous = modules
    modules = snapshot

    for moduleKey, current in pairs(modules) do
        local before = previous[moduleKey]
        if not before
            or before.effective ~= current.effective
            or before.enabled ~= current.enabled
            or before.revision ~= current.revision then
            notify(moduleKey, current, before)
        end
    end
end)

CreateThread(function()
    Wait(500)
    TriggerServerEvent('dex_smallresources:runtime:request')
end)

RegisterNetEvent('esx:playerLoaded', function()
    TriggerServerEvent('dex_smallresources:runtime:request')
end)
