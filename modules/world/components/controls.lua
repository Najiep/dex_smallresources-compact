DexWorldComponents = DexWorldComponents or {}

local disabledControls = {}
local disabledCount = 0
local disablePistolWhip = false
local moduleActive = false
local pistolWhipRelevant = false
local frameRegistered = false

local function refreshWeaponState(weapon, ped)
    pistolWhipRelevant = weapon ~= false
        and weapon ~= nil
        and ped ~= 0
        and ped ~= nil
        and DoesEntityExist(ped)
        and IsPedArmed(ped, 6)
end

local function refreshFromCache()
    refreshWeaponState(cache and cache.weapon or false, cache and cache.ped or 0)
end

local function frame()
    local current = disabledControls
    for index = 1, disabledCount do
        DisableControlAction(0, current[index], true)
    end

    if disablePistolWhip and pistolWhipRelevant then
        DisableControlAction(0, 140, true)
        DisableControlAction(0, 141, true)
        DisableControlAction(0, 142, true)
    end
end

local function syncFrameRegistration()
    local needed = moduleActive and (disabledCount > 0 or (disablePistolWhip and pistolWhipRelevant))

    if needed and not frameRegistered then
        DexWorldFrame.Register('world_controls', frame)
        frameRegistered = true
    elseif not needed and frameRegistered then
        DexWorldFrame.Unregister('world_controls')
        frameRegistered = false
    end
end

local function refreshAndSync()
    refreshFromCache()
    syncFrameRegistration()
end

local function compile(config)
    local source = type(config.disabled) == 'table' and config.disabled or {}
    local nextControls = {}
    for index = 1, #source do
        nextControls[#nextControls + 1] = source[index]
    end

    disabledControls = nextControls
    disabledCount = #nextControls
    disablePistolWhip = config.disablePistolWhip == true
    refreshAndSync()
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

DexWorldComponents.world_controls = {
    Start = function(config)
        moduleActive = true
        compile(config or {})
    end,
    Update = function(config)
        compile(config or {})
    end,
    Stop = function()
        moduleActive = false
        disabledControls = {}
        disabledCount = 0
        disablePistolWhip = false
        pistolWhipRelevant = false
        syncFrameRegistration()
    end
}
