-- Optional HUD compatibility adapter.
-- esx_status remains the source of truth; state bags are only 0-100 display mirrors.
local statusRuntime = nil
local stressRuntime = nil

local function roundPercent(value)
    return math.floor(DexUtils.Clamp(tonumber(value) or 0, 0, 100) + 0.5)
end

local function needsMirrorEnabled()
    return statusRuntime
        and statusRuntime.effective == true
        and statusRuntime.config
        and statusRuntime.config.mirrorStateBags == true
end

local function stressMirrorEnabled()
    return stressRuntime
        and stressRuntime.effective == true
        and stressRuntime.config
        and stressRuntime.config.mirrorStateBag == true
end

local function setLocalState(key, value)
    LocalPlayer.state:set(key, value, false)
end

local function clearMirrors()
    setLocalState('hunger', 0)
    setLocalState('thirst', 0)
    setLocalState('stress', 0)
end

AddEventHandler('esx_status:onTick', function(statuses)
    if type(statuses) ~= 'table' then return end

    local sawHunger = false
    local sawThirst = false
    local sawStress = false

    for _, status in ipairs(statuses) do
        local name = status.name
        local percent = status.percent
        if percent == nil and status.val ~= nil then
            percent = (tonumber(status.val) or 0) / Config.StatusMax * 100
        end

        if name == 'hunger' then
            sawHunger = true
            setLocalState('hunger', needsMirrorEnabled() and roundPercent(percent) or 0)
        elseif name == 'thirst' then
            sawThirst = true
            setLocalState('thirst', needsMirrorEnabled() and roundPercent(percent) or 0)
        elseif name == 'stress' then
            sawStress = true
            setLocalState('stress', stressMirrorEnabled() and roundPercent(percent) or 0)
        end
    end

    if not sawHunger or not needsMirrorEnabled() then setLocalState('hunger', 0) end
    if not sawThirst or not needsMirrorEnabled() then setLocalState('thirst', 0) end
    if not sawStress or not stressMirrorEnabled() then setLocalState('stress', 0) end
end)

DexRuntime.Register('status', function(current)
    statusRuntime = current
    if not needsMirrorEnabled() then
        setLocalState('hunger', 0)
        setLocalState('thirst', 0)
    end
end)

DexRuntime.Register('stress', function(current)
    stressRuntime = current
    if not stressMirrorEnabled() then
        setLocalState('stress', 0)
    end
end)

RegisterNetEvent('esx:onPlayerLogout', clearMirrors)

AddEventHandler('onResourceStop', function(resourceName)
    if resourceName == GetCurrentResourceName() then
        clearMirrors()
    end
end)
