local moduleKeys = {
    'world_density',
    'world_hud',
    'world_controls',
    'world_reticle',
    'world_services',
    'world_ambiance',
    'world_wanted',
    'world_pickups',
    'world_npc_weapon_drops'
}

local active = {}

local function componentFor(moduleKey)
    local component = DexWorldComponents and DexWorldComponents[moduleKey]
    if type(component) ~= 'table' or type(component.Start) ~= 'function' or type(component.Stop) ~= 'function' then
        print(('^1[dex_smallresources]^7 Invalid World component implementation: %s'):format(moduleKey))
        return nil
    end
    return component
end

local function safeCall(moduleKey, component, method, ...)
    local callback = component and component[method]
    if type(callback) ~= 'function' then return false end

    local ok, result = pcall(callback, ...)
    if not ok then
        print(('^1[dex_smallresources]^7 World %s.%s failed: %s'):format(moduleKey, method, tostring(result)))
        return false
    end
    return result ~= false
end

local function stopModule(moduleKey)
    if not active[moduleKey] then return end

    local component = componentFor(moduleKey)
    if component then safeCall(moduleKey, component, 'Stop') end
    active[moduleKey] = false
end

local function startModule(moduleKey, config)
    local component = componentFor(moduleKey)
    if not component then return end

    if safeCall(moduleKey, component, 'Start', config or {}) then
        active[moduleKey] = true
    end
end

local function updateModule(moduleKey, config, previousConfig)
    local component = componentFor(moduleKey)
    if not component then return end

    if type(component.Update) == 'function' then
        if safeCall(moduleKey, component, 'Update', config or {}, previousConfig or {}) then return end
    end

    -- Backward-compatible fallback for any future component that has not yet
    -- adopted Update(). This path is not used by the v1.6 World modules.
    safeCall(moduleKey, component, 'Stop')
    active[moduleKey] = false
    startModule(moduleKey, config)
end

for _, moduleKey in ipairs(moduleKeys) do
    local key = moduleKey
    DexRuntime.Register(key, function(current, previous)
        if not current or current.effective ~= true then
            stopModule(key)
            return
        end

        if not active[key] then
            startModule(key, current.config)
            return
        end

        updateModule(key, current.config, previous and previous.config or nil)
    end)
end

AddEventHandler('onResourceStop', function(resourceName)
    if resourceName ~= GetCurrentResourceName() then return end

    -- Persistent natives restore first; frame callbacks are then cleared once.
    for index = #moduleKeys, 1, -1 do
        stopModule(moduleKeys[index])
    end

    DexWorldFrame.Clear()
end)
