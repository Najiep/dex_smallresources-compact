local currentRuntime = nil
local statusReady = false
local stressRegistered = false
local generation = 0

local function isActive()
    return currentRuntime and currentRuntime.effective == true
        and DexStatusCore and DexStatusCore.IsActive and DexStatusCore.IsActive()
end

local function isCurrent(token)
    return token == generation and isActive()
end

local function getConfig()
    return currentRuntime and currentRuntime.config or {}
end

local function getJobMultiplier()
    local config = getConfig()
    local modifiers = config.jobModifiers or {}
    local job = ESX.PlayerData and ESX.PlayerData.job
    local jobName = job and job.name
    if not jobName then return 1.0 end

    local multiplier = tonumber(modifiers[jobName])
    if multiplier == nil then return 1.0 end
    return DexUtils.Clamp(multiplier, 0.0, 2.0)
end

local function getStress()
    local value = 0
    TriggerEvent('esx_status:getStatus', 'stress', function(status)
        value = status.getPercent and status.getPercent() or DexUtils.RawToPercent(status.val)
    end)
    return value
end

local function setStress(amount)
    if not isActive() then return false end
    TriggerEvent('esx_status:set', 'stress', DexUtils.PercentToRaw(amount))
    return true
end

local function addStress(amount, _reason)
    if not isActive() then return false end

    amount = DexUtils.Clamp(amount, 0, 100) * getJobMultiplier()
    if amount <= 0 then return false end

    TriggerEvent('esx_status:add', 'stress', DexUtils.PercentToRaw(amount))
    return true
end

local function removeStress(amount)
    if not isActive() then return false end
    amount = DexUtils.Clamp(amount, 0, 100)
    TriggerEvent('esx_status:remove', 'stress', DexUtils.PercentToRaw(amount))
    return true
end

local function registerStress()
    if stressRegistered or not statusReady or not isActive() then return end

    TriggerEvent('esx_status:registerStatus', 'stress', 0, '#A855F7',
        function() return false end,
        function(_) end
    )

    stressRegistered = true
end

local function unregisterStress()
    if not stressRegistered then return end
    TriggerEvent('esx_status:unregisterStatus', 'stress')
    stressRegistered = false
end

local function stop(unregister)
    generation = generation + 1
    DexStressEffects.Cleanup()

    if unregister then
        unregisterStress()
    end
end

local function start()
    if not isActive() or not statusReady then return end

    registerStress()

    generation = generation + 1
    local token = generation
    local config = DexUtils.DeepCopy(getConfig())

    DexStressSources.Start(token, isCurrent, config, addStress)
    DexStressEffects.Start(token, isCurrent, config)
end

AddEventHandler('esx_status:loaded', function()
    -- esx_status:loaded means the registry for this status session is ready.
    -- Treat it as a fresh registry so Status ON/OFF cycles cannot duplicate stress.
    stressRegistered = false
    statusReady = true

    if isActive() then
        stop(false)
        start()
    end
end)

RegisterNetEvent('dex_smallresources:stress:mutate', function(operation, amount)
    amount = DexUtils.Clamp(amount, 0, 100)

    if operation == 'add' then
        addStress(amount, 'server_export')
    elseif operation == 'remove' then
        removeStress(amount)
    elseif operation == 'set' then
        setStress(amount)
    end
end)

DexRuntime.Register('stress', function(current, previous)
    local wasEffective = previous and previous.effective == true or false

    if not current or not current.effective then
        -- Stress can be disabled independently while Status remains active. Send a
        -- one-shot zero snapshot before unregistering so esx_status:onTick HUDs and
        -- statebag HUDs both immediately show 0%. This does not overwrite saved DB
        -- status values; re-enabling can restore the previous persisted value.
        if wasEffective and DexStatusCore and DexStatusCore.IsActive and DexStatusCore.IsActive() and DexStatusCore.PublishSnapshot then
            DexStatusCore.PublishSnapshot({ stress = 0 }, false)
        end

        currentRuntime = current
        stop(true)

        return
    end

    currentRuntime = current

    if wasEffective then
        -- Config revision only: restart producers/effects, keep the existing
        -- native ESX status object registered exactly once.
        stop(false)
        start()
        return
    end

    start()
end)

RegisterNetEvent('esx:onPlayerLogout', function()
    statusReady = false
    stop(true)
end)

AddEventHandler('onResourceStop', function(resourceName)
    if resourceName ~= GetCurrentResourceName() then return end
    DexStressEffects.Cleanup()
end)

exports('GetStress', getStress)
exports('AddStress', function(amount) return addStress(amount, 'export') end)
exports('RemoveStress', removeStress)
exports('SetStress', setStress)
exports('ResetStress', function() return setStress(0) end)
