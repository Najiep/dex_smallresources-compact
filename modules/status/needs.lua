-- Dex-owned hunger/thirst decay and zero-needs damage.
-- Food/drink resources keep using the default esx_status:add/remove/set API.
local generation = 0
local warnedExternalDamage = false
local runtime = nil

local function getConfig()
    return runtime and runtime.config or (DexStatusCore and DexStatusCore.GetConfig and DexStatusCore.GetConfig()) or {}
end

local function debugPrint(message, ...)
    local config = getConfig()
    if config.debug then
        print(('[dex_smallresources:needs] ' .. message):format(...))
    end
end

local function isActive(token)
    return token == generation
        and runtime
        and runtime.effective == true
        and DexStatusCore
        and DexStatusCore.IsActive
        and DexStatusCore.IsActive()
end

local function statusPercent(name)
    local status = DexStatusCore and DexStatusCore.Get and DexStatusCore.Get(name)
    if not status then return nil end
    if type(status.getPercent) == 'function' then
        return DexUtils.Clamp(status.getPercent(), 0, 100)
    end
    return DexUtils.RawToPercent(status.val)
end

local function shouldUseDexDamage(damageConfig)
    local owner = damageConfig.owner or 'auto'
    if owner == 'external' then return false end
    if owner == 'dex' then return true end

    local basicNeedsState = GetResourceState('esx_basicneeds')
    local externalActive = basicNeedsState == 'started' or basicNeedsState == 'starting'
    if externalActive then
        if not warnedExternalDamage then
            warnedExternalDamage = true
            debugPrint('Damage owner AUTO: esx_basicneeds detected, Dex damage suppressed to avoid double damage')
        end
        return false
    end

    warnedExternalDamage = false
    return true
end

local function playerCanTakeNeedsDamage()
    if not ESX.PlayerLoaded then return false end

    local ped = PlayerPedId()
    if not ped or ped == 0 or not DoesEntityExist(ped) or IsEntityDead(ped) then return false end
    return true, ped
end

local function startWorkers()
    generation = generation + 1
    local token = generation
    if not runtime or not runtime.effective or not DexStatusCore.IsActive() then return end

    local config = DexUtils.DeepCopy(getConfig())
    local needs = config.needs or {}
    local decay = needs.decay or {}
    local damage = config.damage or {}

    if decay.enabled ~= false then
        CreateThread(function()
            local interval = math.max(1, math.floor(tonumber(decay.intervalSeconds) or 60)) * 1000

            while isActive(token) do
                Wait(interval)
                if not isActive(token) then break end

                local hungerConfig = needs.hunger or {}
                local thirstConfig = needs.thirst or {}

                if hungerConfig.enabled ~= false then
                    local percent = tonumber(hungerConfig.decayPercent) or 1
                    local amount = DexUtils.PercentToRaw(percent)
                    if amount > 0 then
                        TriggerEvent('esx_status:remove', 'hunger', amount)
                        debugPrint('Hunger decay -%.2f%%', percent)
                    end
                end

                if thirstConfig.enabled ~= false then
                    local percent = tonumber(thirstConfig.decayPercent) or 1
                    local amount = DexUtils.PercentToRaw(percent)
                    if amount > 0 then
                        TriggerEvent('esx_status:remove', 'thirst', amount)
                        debugPrint('Thirst decay -%.2f%%', percent)
                    end
                end
            end
        end)
    end

    if damage.enabled ~= false then
        CreateThread(function()
            local interval = math.max(1, math.floor(tonumber(damage.intervalSeconds) or 10)) * 1000

            while isActive(token) do
                Wait(interval)
                if not isActive(token) then break end

                if shouldUseDexDamage(damage) then
                    local canDamage, ped = playerCanTakeNeedsDamage()
                    if canDamage then
                        local hunger = statusPercent('hunger')
                        local thirst = statusPercent('thirst')
                        local hungerConfig = needs.hunger or {}
                        local thirstConfig = needs.thirst or {}
                        local starvation = damage.starvation or {}
                        local dehydration = damage.dehydration or {}
                        local hungerDamage = 0
                        local thirstDamage = 0

                        if hungerConfig.enabled ~= false and hunger ~= nil and hunger <= 0 and starvation.enabled ~= false then
                            hungerDamage = math.max(0, math.floor(tonumber(starvation.amount) or 5))
                        end

                        if thirstConfig.enabled ~= false and thirst ~= nil and thirst <= 0 and dehydration.enabled ~= false then
                            thirstDamage = math.max(0, math.floor(tonumber(dehydration.amount) or 5))
                        end

                        local totalDamage
                        if damage.stack == false then
                            totalDamage = math.max(hungerDamage, thirstDamage)
                        else
                            totalDamage = hungerDamage + thirstDamage
                        end

                        if totalDamage > 0 then
                            ApplyDamageToPed(ped, totalDamage, false)
                            debugPrint('Needs damage %d HP (hunger=%.2f thirst=%.2f stack=%s)', totalDamage, hunger or -1, thirst or -1, tostring(damage.stack ~= false))
                        end
                    end
                end
            end
        end)
    end
end

DexRuntime.Register('status', function(current)
    runtime = current
    startWorkers()
end)

AddEventHandler('dex_smallresources:status:sessionStarted', startWorkers)
AddEventHandler('dex_smallresources:status:sessionStopped', function()
    generation = generation + 1
end)

RegisterNetEvent('esx:onPlayerLogout', function()
    generation = generation + 1
end)

AddEventHandler('onResourceStop', function(resourceName)
    if resourceName == GetCurrentResourceName() then
        generation = generation + 1
    end
end)
