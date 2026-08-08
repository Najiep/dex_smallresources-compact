local function isEnabled()
    return DexModuleManager and DexModuleManager.IsEffective('stress')
end

local function normalizeTarget(source)
    source = tonumber(source)
    if not source or source <= 0 or not GetPlayerName(source) then return nil end
    return source
end

local function mutate(source, operation, amount)
    if not isEnabled() then return false end
    source = normalizeTarget(source)
    amount = tonumber(amount)
    if not source or not amount then return false end
    amount = DexUtils.Clamp(amount, 0, 100)
    TriggerClientEvent('dex_smallresources:stress:mutate', source, operation, amount)
    return true
end

local function getStress(source)
    source = normalizeTarget(source)
    if not source then return 0 end
    local xPlayer = ESX.GetPlayerFromId(source)
    if not xPlayer or type(xPlayer.get) ~= 'function' then return 0 end
    local statuses = xPlayer.get('status')
    if type(statuses) ~= 'table' then return 0 end

    for _, entry in ipairs(statuses) do
        if entry.name == 'stress' then
            return entry.percent ~= nil and DexUtils.Clamp(entry.percent, 0, 100) or DexUtils.RawToPercent(entry.val)
        end
    end
    return 0
end

exports('GetPlayerStress', getStress)
exports('AddPlayerStress', function(source, amount) return mutate(source, 'add', amount) end)
exports('RemovePlayerStress', function(source, amount) return mutate(source, 'remove', amount) end)
exports('SetPlayerStress', function(source, amount) return mutate(source, 'set', amount) end)
exports('ResetPlayerStress', function(source) return mutate(source, 'set', 0) end)

-- Friendly aliases for integrations migrating from standalone stress resources.
exports('getStress', getStress)
exports('gainStress', function(source, amount) return mutate(source, 'add', amount) end)
exports('relieveStress', function(source, amount) return mutate(source, 'remove', amount) end)
