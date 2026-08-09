DexWorldComponents = DexWorldComponents or {}

local moduleActive = false
local hideDefault = false
local reticleRelevant = false
local frameRegistered = false

local function frame()
    HideHudComponentThisFrame(14)
end

local function refreshWeaponState(weapon, ped)
    reticleRelevant = weapon ~= false
        and weapon ~= nil
        and ped ~= 0
        and ped ~= nil
        and DoesEntityExist(ped)
        and IsPedArmed(ped, 6)
end

local function refreshFromCache()
    refreshWeaponState(cache and cache.weapon or false, cache and cache.ped or 0)
end

local function syncFrameRegistration()
    local needed = moduleActive and hideDefault and reticleRelevant

    if needed and not frameRegistered then
        DexWorldFrame.Register('world_reticle', frame)
        frameRegistered = true
    elseif not needed and frameRegistered then
        DexWorldFrame.Unregister('world_reticle')
        frameRegistered = false
    end
end

local function refreshAndSync()
    refreshFromCache()
    syncFrameRegistration()
end

if lib and lib.onCache then
    -- ox_lib invokes cache listeners with the incoming value while cache.<key>
    -- can still represent the previous value during the callback. Use the
    -- callback value explicitly and combine it with the other cached key.
    lib.onCache('weapon', function(value)
        refreshWeaponState(value, cache and cache.ped or 0)
        syncFrameRegistration()
    end)

    lib.onCache('ped', function(value)
        refreshWeaponState(cache and cache.weapon or false, value)
        syncFrameRegistration()
    end)
end

DexWorldComponents.world_reticle = {
    Start = function(config)
        moduleActive = true
        hideDefault = config and config.hideDefault == true or false
        refreshAndSync()
    end,
    Update = function(config)
        hideDefault = config and config.hideDefault == true or false
        refreshAndSync()
    end,
    Stop = function()
        moduleActive = false
        hideDefault = false
        reticleRelevant = false
        syncFrameRegistration()
    end
}
