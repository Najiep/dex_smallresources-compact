DexStressEffects = DexStressEffects or {}

local function getStressPercent()
    local value = 0
    TriggerEvent('esx_status:getStatus', 'stress', function(status)
        if status then
            value = status.getPercent and status.getPercent() or DexUtils.RawToPercent(status.val)
        end
    end)
    return value
end

local function randomInteger(minimum, maximum)
    minimum = math.floor(tonumber(minimum) or 0)
    maximum = math.floor(tonumber(maximum) or minimum)
    if maximum < minimum then minimum, maximum = maximum, minimum end
    return math.random(minimum, maximum)
end

local function severityFor(stress, effects)
    local medium = tonumber(effects.mediumThreshold) or 50
    local high = tonumber(effects.highThreshold) or 75
    local extreme = tonumber(effects.extremeThreshold) or 90

    if stress < medium then return 0, medium, high, extreme end
    if stress >= extreme then return 3, medium, high, extreme end
    if stress >= high then return 2, medium, high, extreme end
    return 1, medium, high, extreme
end

local function normalizedIntensity(stress, medium, extreme)
    return DexUtils.Clamp((stress - medium) / math.max(1, extreme - medium), 0.0, 1.0)
end

local function getEffectInterval(stress, effects, medium, extreme)
    local minimum = math.floor(tonumber(effects.minimumInterval) or 15000)
    local maximum = math.floor(tonumber(effects.maximumInterval) or 60000)
    if maximum < minimum then minimum, maximum = maximum, minimum end

    local intensity = normalizedIntensity(stress, medium, extreme)
    local upper = math.floor(maximum - ((maximum - minimum) * intensity))
    upper = math.max(minimum, upper)
    return randomInteger(minimum, upper)
end

local function cleanupPedMotionBlur()
    local ped = PlayerPedId()
    if DoesEntityExist(ped) then
        SetPedMotionBlur(ped, false)
    end
end

function DexStressEffects.Cleanup()
    if IsGameplayCamShaking() then
        StopGameplayCamShaking(true)
    end
    TriggerScreenblurFadeOut(0.0)
    ClearTimecycleModifier()
    SetTimecycleModifierStrength(0.0)
    cleanupPedMotionBlur()
end

local function applyPulse(token, isCurrent, effects, stress, severity, medium, extreme)
    if not isCurrent(token) then return end

    local intensity = normalizedIntensity(stress, medium, extreme)
    local blur = effects.blur or {}
    local timecycle = effects.timecycle or {}
    local shake = effects.shake or {}
    local motionBlur = effects.motionBlur or {}

    local pulseDuration = 650 + (severity * 250)

    if blur.enabled then
        local minimum = tonumber(blur.minDuration) or 600
        local maximum = tonumber(blur.maxDuration) or 1400
        if maximum < minimum then minimum, maximum = maximum, minimum end
        pulseDuration = math.floor(minimum + ((maximum - minimum) * intensity))
        TriggerScreenblurFadeIn(250.0)
    end

    if timecycle.enabled then
        local minStrength = tonumber(timecycle.minStrength) or 0.10
        local maxStrength = tonumber(timecycle.maxStrength) or 0.45
        local strength = minStrength + ((maxStrength - minStrength) * intensity)
        SetTimecycleModifier(timecycle.name or 'REDMIST_blend')
        SetTimecycleModifierStrength(DexUtils.Clamp(strength, 0.0, 1.0))
    end

    if shake.enabled then
        local minAmplitude = tonumber(shake.minAmplitude) or 0.05
        local maxAmplitude = tonumber(shake.maxAmplitude) or 0.30
        local amplitude = minAmplitude + ((maxAmplitude - minAmplitude) * intensity)
        ShakeGameplayCam(shake.type or 'DRUNK_SHAKE', amplitude)
    end

    if motionBlur.enabled then
        local ped = PlayerPedId()
        if DoesEntityExist(ped) then SetPedMotionBlur(ped, true) end
    end

    local waited = 0
    while waited < pulseDuration and isCurrent(token) do
        local step = math.min(100, pulseDuration - waited)
        Wait(step)
        waited = waited + step
    end

    TriggerScreenblurFadeOut(400.0)
    if IsGameplayCamShaking() then StopGameplayCamShaking(true) end
    ClearTimecycleModifier()
    SetTimecycleModifierStrength(0.0)
    cleanupPedMotionBlur()
end

local function maybeStumble(effects, stress, now, nextStumbleAt)
    local stumble = effects.stumble or {}
    if not stumble.enabled or stress < (tonumber(stumble.minStress) or 90) or now < nextStumbleAt then
        return nextStumbleAt
    end

    local ped = PlayerPedId()
    if DoesEntityExist(ped)
        and not IsEntityDead(ped)
        and IsPedOnFoot(ped)
        and not IsPedSwimming(ped)
        and not IsPedRagdoll(ped) then
        local duration = randomInteger(stumble.durationMin or 900, stumble.durationMax or 1800)
        SetPedToRagdoll(ped, duration, duration, 0, false, false, false)
    end

    return now + randomInteger(stumble.minDelay or 12000, stumble.maxDelay or 26000)
end

local function maybeForcedSteering(effects, stress, extreme)
    local steering = effects.forcedSteering or {}
    if not steering.enabled or stress < extreme then return end
    if math.random() > (tonumber(steering.chance) or 0.10) then return end

    local ped = PlayerPedId()
    if not DoesEntityExist(ped) or not IsPedInAnyVehicle(ped, false) then return end

    local vehicle = GetVehiclePedIsIn(ped, false)
    if vehicle ~= 0 and GetPedInVehicleSeat(vehicle, -1) == ped then
        local action = math.random() < 0.5 and 7 or 8
        TaskVehicleTempAction(ped, vehicle, action, math.floor(tonumber(steering.duration) or 180))
    end
end

function DexStressEffects.Start(token, isCurrent, config)
    local effects = config.effects or {}
    if not effects.enabled then
        DexStressEffects.Cleanup()
        return
    end

    CreateThread(function()
        local nextEffectAt = 0
        local nextStumbleAt = 0

        while isCurrent(token) do
            local now = GetGameTimer()
            local stress = getStressPercent()
            local severity, medium, _, extreme = severityFor(stress, effects)

            if severity == 0 then
                DexStressEffects.Cleanup()
                nextEffectAt = now + 2500
                Wait(1000)
            else
                nextStumbleAt = maybeStumble(effects, stress, now, nextStumbleAt)

                if now >= nextEffectAt then
                    applyPulse(token, isCurrent, effects, stress, severity, medium, extreme)
                    if not isCurrent(token) then break end

                    maybeForcedSteering(effects, stress, extreme)
                    nextEffectAt = GetGameTimer() + getEffectInterval(stress, effects, medium, extreme)
                end

                Wait(500)
            end
        end

        DexStressEffects.Cleanup()
    end)
end
