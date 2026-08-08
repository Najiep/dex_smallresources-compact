DexStressEffects = DexStressEffects or {}

local function getStressPercent()
    local value = 0
    TriggerEvent('esx_status:getStatus', 'stress', function(status)
        if status then value = status.getPercent and status.getPercent() or DexUtils.RawToPercent(status.val) end
    end)
    return value
end

local function randomInterval(minimum, maximum)
    minimum = math.floor(tonumber(minimum) or 15000)
    maximum = math.floor(tonumber(maximum) or 60000)
    if maximum < minimum then minimum, maximum = maximum, minimum end
    return math.random(minimum, maximum)
end

function DexStressEffects.Cleanup()
    StopGameplayCamShaking(true)
    TriggerScreenblurFadeOut(0.0)
    ClearTimecycleModifier()
end

function DexStressEffects.Start(token, isCurrent, config)
    local effects = config.effects or {}
    if not effects.enabled then
        DexStressEffects.Cleanup()
        return
    end

    CreateThread(function()
        while isCurrent(token) do
            local stress = getStressPercent()
            local medium = tonumber(effects.mediumThreshold) or 50
            local high = tonumber(effects.highThreshold) or 75
            local extreme = tonumber(effects.extremeThreshold) or 90
            local minimumInterval = tonumber(effects.minimumInterval) or 15000
            local maximumInterval = tonumber(effects.maximumInterval) or 60000

            if stress < medium then
                Wait(5000)
            else
                local severity = 1
                if stress >= extreme then severity = 3 elseif stress >= high then severity = 2 end

                if effects.blur then
                    TriggerScreenblurFadeIn(250.0)
                    Wait(350 + (severity * 250))
                    TriggerScreenblurFadeOut(500.0)
                end

                if effects.cameraShake then
                    ShakeGameplayCam('SMALL_EXPLOSION_SHAKE', 0.02 + (severity * 0.015))
                    SetTimeout(700, function()
                        StopGameplayCamShaking(true)
                    end)
                end

                if effects.timecycle then
                    SetTimecycleModifier('spectator5')
                    SetTimecycleModifierStrength(math.min(0.15 + severity * 0.08, 0.45))
                    SetTimeout(1200, function()
                        ClearTimecycleModifier()
                    end)
                end

                local ped = PlayerPedId()
                if stress >= extreme and effects.ragdoll and IsPedOnFoot(ped) and not IsPedRagdoll(ped) and math.random() <= 0.20 then
                    SetPedToRagdoll(ped, 900, 900, 0, false, false, false)
                end

                if stress >= extreme and effects.forcedSteering and IsPedInAnyVehicle(ped, false) and math.random() <= 0.15 then
                    local vehicle = GetVehiclePedIsIn(ped, false)
                    if vehicle ~= 0 and GetPedInVehicleSeat(vehicle, -1) == ped then
                        TaskVehicleTempAction(ped, vehicle, math.random() < 0.5 and 7 or 8, 180)
                    end
                end

                local factor = severity == 3 and 0.25 or (severity == 2 and 0.55 or 0.85)
                local upper = math.max(minimumInterval, math.floor(maximumInterval * factor))
                Wait(randomInterval(minimumInterval, upper))
            end
        end
        DexStressEffects.Cleanup()
    end)
end
