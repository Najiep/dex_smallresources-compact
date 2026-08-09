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

local function changed(current, previous)
    if current == nil or previous == nil then return current ~= previous end
    return previous.effective ~= current.effective
        or previous.enabled ~= current.enabled
        or previous.revision ~= current.revision
end

function DexRuntime.Get(moduleKey)
    return modules[moduleKey]
end

function DexRuntime.GetAll()
    return modules
end

function DexRuntime.IsEffective(moduleKey)
    return modules[moduleKey] and modules[moduleKey].effective == true or false
end

function DexRuntime.Register(moduleKey, callback)
    listeners[moduleKey] = listeners[moduleKey] or {}
    listeners[moduleKey][#listeners[moduleKey] + 1] = callback
    if modules[moduleKey] then callback(modules[moduleKey], nil) end
end

-- Full snapshots are intentionally reserved for bootstrap/reconnect.
RegisterNetEvent('dex_smallresources:runtime:update', function(snapshot)
    if type(snapshot) ~= 'table' then return end

    local previous = modules
    modules = snapshot

    for moduleKey, current in pairs(modules) do
        local before = previous[moduleKey]
        if changed(current, before) then
            notify(moduleKey, current, before)
        end
    end

    -- Fail closed for a module removed from a future schema/runtime snapshot.
    for moduleKey, before in pairs(previous) do
        if modules[moduleKey] == nil then
            notify(moduleKey, nil, before)
        end
    end
end)

-- Normal config edits send only changed runtime entries.
RegisterNetEvent('dex_smallresources:runtime:patch', function(moduleKey, entry)
    if type(moduleKey) ~= 'string' or type(entry) ~= 'table' then return end

    local previous = modules[moduleKey]
    modules[moduleKey] = entry

    if changed(entry, previous) then
        notify(moduleKey, entry, previous)
    end
end)

CreateThread(function()
    Wait(500)
    TriggerServerEvent('dex_smallresources:runtime:request')
end)

RegisterNetEvent('esx:playerLoaded', function()
    TriggerServerEvent('dex_smallresources:runtime:request')
end)
