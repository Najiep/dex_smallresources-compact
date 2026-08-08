local currentRuntime = nil
local statusReady = false
local generation = 0

local function isActive()
    return currentRuntime and currentRuntime.effective == true and DexRuntime.IsEffective('status')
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
        if status then value = status.getPercent and status.getPercent() or DexUtils.RawToPercent(status.val) end
    end)
    return value
end

local function setStress(amount)
    if not isActive() then return false end
    TriggerEvent('esx_status:set', 'stress', DexUtils.PercentToRaw(amount))
    return true
end

local function addStress(amount, reason)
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
    TriggerEvent('esx_status:registerStatus', 'stress', 0, '#A855F7',
        function() return false end,
        function(_) end
    )
end

local function stop()
    generation = generation + 1
    DexStressEffects.Cleanup()
    DexStressCompatibility.Reset()
end

local function start()
    if not isActive() or not statusReady then return end
    generation = generation + 1
    local token = generation
    local config = DexUtils.DeepCopy(getConfig())

    registerStress()
    DexStressSources.Start(token, isCurrent, config, addStress)
    DexStressEffects.Start(token, isCurrent, config)
end

AddEventHandler('esx_status:loaded', function()
    statusReady = true
    if isActive() then
        stop()
        start()
    end
end)

AddEventHandler('esx_status:onTick', function(statuses)
    if type(statuses) ~= 'table' then return end
    local config = getConfig()
    for _, status in ipairs(statuses) do
        if status.name == 'stress' then
            DexStressCompatibility.Mirror(status.percent or DexUtils.RawToPercent(status.val), isActive() and config.mirrorStateBag == true)
            return
        end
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

DexRuntime.Register('stress', function(current)
    currentRuntime = current
    stop()
    if current and current.effective then start() end
end)

RegisterNetEvent('esx:onPlayerLogout', function()
    statusReady = false
    stop()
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
