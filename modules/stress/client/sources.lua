DexStressSources = DexStressSources or {}

local function randomBetween(minimum, maximum)
    minimum = tonumber(minimum) or 0
    maximum = tonumber(maximum) or minimum
    if maximum < minimum then minimum, maximum = maximum, minimum end
    return minimum + (maximum - minimum) * math.random()
end

local function buildWeaponIgnoreSet(items)
    local ignored = {}
    for _, weaponName in ipairs(type(items) == 'table' and items or {}) do
        if type(weaponName) == 'string' then ignored[joaat(weaponName)] = true end
    end
    return ignored
end

function DexStressSources.Start(token, isCurrent, config, addStress)
    local sources = config.sources or {}
    local shooting = sources.shooting or {}
    local speeding = sources.speeding or {}
    local crash = sources.crash or {}
    local explosion = sources.explosion or {}
    local damage = sources.damage or {}
    local melee = sources.melee or {}
    local lowHealth = sources.lowHealth or {}
    local freefall = sources.freefall or {}
    local ignoredWeapons = buildWeaponIgnoreSet(shooting.ignoredWeapons)

    -- Weapon stress is the only source that benefits from a short poll interval.
    -- The loop sleeps aggressively whenever the player is not armed.
    CreateThread(function()
        local lastShotStress = 0
        while isCurrent(token) do
            local ped = PlayerPedId()
            local armed = DoesEntityExist(ped) and IsPedArmed(ped, 4)
            local waitTime = armed and 40 or 750

            if shooting.enabled and armed and IsPedShooting(ped) then
                local now = GetGameTimer()
                local weapon = GetSelectedPedWeapon(ped)
                local silenced = IsPedCurrentWeaponSilenced(ped)

                if not ignoredWeapons[weapon]
                    and (not shooting.ignoreSilenced or not silenced)
                    and now - lastShotStress >= (tonumber(shooting.cooldown) or 750)
                    and math.random() <= (tonumber(shooting.chance) or 0.30) then
                    lastShotStress = now
                    addStress(randomBetween(shooting.minGain, shooting.maxGain), 'shooting')
                end
            end

            Wait(waitTime)
        end
    end)

    -- Vehicle-only sources share one adaptive loop so speed/crash checks do not
    -- create multiple permanent threads doing the same vehicle lookups.
    CreateThread(function()
        local lastVehicle = 0
        local lastBodyHealth = nil
        local lastSpeedStress = 0
        local lastCrashStress = 0

        while isCurrent(token) do
            local ped = PlayerPedId()
            local vehicle = GetVehiclePedIsIn(ped, false)
            local driver = vehicle ~= 0 and GetPedInVehicleSeat(vehicle, -1) == ped
            local now = GetGameTimer()

            if driver then
                if vehicle ~= lastVehicle then
                    lastVehicle = vehicle
                    lastBodyHealth = GetVehicleBodyHealth(vehicle)
                end

                if speeding.enabled then
                    local multiplier = speeding.unit == 'mph' and 2.236936 or 3.6
                    local speed = GetEntitySpeed(vehicle) * multiplier
                    local threshold = tonumber(speeding.threshold) or 130

                    if speeding.seatbeltAware and LocalPlayer.state.seatbelt then
                        threshold = tonumber(speeding.seatbeltThreshold) or threshold
                    end

                    if speed >= threshold and now - lastSpeedStress >= (tonumber(speeding.cooldown) or 3000) then
                        lastSpeedStress = now
                        addStress(randomBetween(speeding.minGain, speeding.maxGain), 'speeding')
                    end
                end

                if crash.enabled then
                    local bodyHealth = GetVehicleBodyHealth(vehicle)
                    if lastBodyHealth then
                        local loss = lastBodyHealth - bodyHealth
                        local minimumDamage = tonumber(crash.minimumDamage) or 75

                        if loss >= minimumDamage and now - lastCrashStress >= (tonumber(crash.cooldown) or 3000) then
                            lastCrashStress = now
                            local gain = math.min(
                                tonumber(crash.maximumGain) or 15,
                                loss * (tonumber(crash.multiplier) or 0.025)
                            )
                            addStress(gain, 'vehicle_crash')
                        end
                    end
                    lastBodyHealth = bodyHealth
                end
            else
                lastVehicle = 0
                lastBodyHealth = nil
            end

            Wait(driver and 500 or 1000)
        end
    end)

    -- Player-state sources share a 500 ms loop. This is responsive enough for
    -- damage/melee/freefall while avoiding the Wait(0)/Wait(1) patterns found in
    -- older standalone stress resources.
    CreateThread(function()
        local lastHealth = GetEntityHealth(PlayerPedId())
        local lastDamageStress = 0
        local lastMeleeStress = 0
        local lastFreefallStress = 0
        local freefallStartedAt = nil
        local lastLowHealthStress = 0
        local lastExplosionStress = 0

        while isCurrent(token) do
            local ped = PlayerPedId()
            local exists = DoesEntityExist(ped)
            local health = exists and GetEntityHealth(ped) or 0
            local now = GetGameTimer()

            if exists and not IsEntityDead(ped) then
                if damage.enabled and lastHealth > 0 and health < lastHealth then
                    local loss = lastHealth - health
                    if loss >= (tonumber(damage.minimumDamage) or 5)
                        and now - lastDamageStress >= (tonumber(damage.cooldown) or 1500) then
                        lastDamageStress = now
                        addStress(math.min(
                            tonumber(damage.maximumGain) or 10,
                            loss * (tonumber(damage.multiplier) or 0.20)
                        ), 'damage')
                    end
                end

                if melee.enabled and IsPedInMeleeCombat(ped)
                    and now - lastMeleeStress >= (tonumber(melee.cooldown) or 4000) then
                    lastMeleeStress = now
                    addStress(tonumber(melee.gain) or 2, 'melee')
                end

                if freefall.enabled and (IsPedFalling(ped) or IsPedInParachuteFreeFall(ped)) then
                    freefallStartedAt = freefallStartedAt or now
                    if now - freefallStartedAt >= (tonumber(freefall.minimumDuration) or 1500)
                        and now - lastFreefallStress >= (tonumber(freefall.cooldown) or 5000) then
                        lastFreefallStress = now
                        addStress(tonumber(freefall.gain) or 4, 'freefall')
                    end
                else
                    freefallStartedAt = nil
                end

                if lowHealth.enabled and health > 0 and health <= (tonumber(lowHealth.threshold) or 140)
                    and now - lastLowHealthStress >= (tonumber(lowHealth.interval) or 15000) then
                    lastLowHealthStress = now
                    addStress(tonumber(lowHealth.gain) or 1, 'low_health')
                end

                if explosion.enabled and now - lastExplosionStress >= (tonumber(explosion.cooldown) or 3000) then
                    local coords = GetEntityCoords(ped)
                    local radius = tonumber(explosion.radius) or 20.0
                    if IsExplosionInSphere(-1, coords.x, coords.y, coords.z, radius) then
                        lastExplosionStress = now
                        addStress(tonumber(explosion.gain) or 8, 'explosion')
                    end
                end
            else
                freefallStartedAt = nil
            end

            lastHealth = health
            Wait(500)
        end
    end)
end
