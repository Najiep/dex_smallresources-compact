DexWorldComponents = DexWorldComponents or {}

local AUDIO_SCENE = 'CHARACTER_CHANGE_IN_SKY_SCENE'
local current = nil
local audioSceneStarted = false
local appliedScenarioTypes = {}
local appliedScenarioGroups = {}

local function asSet(list)
    local output = {}
    if type(list) ~= 'table' then return output end
    for index = 1, #list do
        output[list[index]] = true
    end
    return output
end

local function normalize(config)
    config = config or {}
    return {
        ambientAudio = config.ambientAudio == true,
        policeScanner = config.policeScanner == true,
        garbageTrucks = config.garbageTrucks == true,
        randomCops = config.randomCops == true,
        distantSirens = config.distantSirens == true,
        farDrawVehicles = config.farDrawVehicles == true,
        idleCamera = config.idleCamera == true,
        scenarioTypes = asSet(config.disabledScenarioTypes),
        scenarioGroups = asSet(config.disabledScenarioGroups)
    }
end

local function setAmbientAudio(enabled)
    if enabled then
        if audioSceneStarted then
            StopAudioScene(AUDIO_SCENE)
            audioSceneStarted = false
        end
    elseif not audioSceneStarted then
        StartAudioScene(AUDIO_SCENE)
        audioSceneStarted = true
    end
end

local function setRandomCops(enabled)
    SetCreateRandomCops(enabled)
    SetCreateRandomCopsNotOnScenarios(enabled)
    SetCreateRandomCopsOnScenarios(enabled)
end

local function applyBooleanState(nextState, previous)
    if not previous or previous.ambientAudio ~= nextState.ambientAudio then
        setAmbientAudio(nextState.ambientAudio)
    end
    if not previous or previous.policeScanner ~= nextState.policeScanner then
        SetAudioFlag('PoliceScannerDisabled', not nextState.policeScanner)
    end
    if not previous or previous.garbageTrucks ~= nextState.garbageTrucks then
        SetGarbageTrucks(nextState.garbageTrucks)
    end
    if not previous or previous.randomCops ~= nextState.randomCops then
        setRandomCops(nextState.randomCops)
    end
    if not previous or previous.distantSirens ~= nextState.distantSirens then
        DistantCopCarSirens(nextState.distantSirens)
    end
    if not previous or previous.farDrawVehicles ~= nextState.farDrawVehicles then
        SetFarDrawVehicles(nextState.farDrawVehicles)
    end
    if not previous or previous.idleCamera ~= nextState.idleCamera then
        DisableIdleCamera(not nextState.idleCamera)
        DisableVehiclePassengerIdleCamera(not nextState.idleCamera)
    end
end

local function reconcileSet(nextSet, appliedSet, setter)
    for name in pairs(appliedSet) do
        if not nextSet[name] then
            setter(name, true)
            appliedSet[name] = nil
        end
    end

    for name in pairs(nextSet) do
        if not appliedSet[name] then
            setter(name, false)
            appliedSet[name] = true
        end
    end
end

local function apply(nextState)
    applyBooleanState(nextState, current)
    reconcileSet(nextState.scenarioTypes, appliedScenarioTypes, SetScenarioTypeEnabled)
    reconcileSet(nextState.scenarioGroups, appliedScenarioGroups, SetScenarioGroupEnabled)
    current = nextState
end

local function restore()
    for scenarioName in pairs(appliedScenarioTypes) do
        SetScenarioTypeEnabled(scenarioName, true)
    end
    for groupName in pairs(appliedScenarioGroups) do
        SetScenarioGroupEnabled(groupName, true)
    end
    appliedScenarioTypes = {}
    appliedScenarioGroups = {}

    if audioSceneStarted then
        StopAudioScene(AUDIO_SCENE)
        audioSceneStarted = false
    end

    SetAudioFlag('PoliceScannerDisabled', false)
    SetGarbageTrucks(true)
    setRandomCops(true)
    DistantCopCarSirens(true)
    SetFarDrawVehicles(true)
    DisableIdleCamera(false)
    DisableVehiclePassengerIdleCamera(false)
    current = nil
end

DexWorldComponents.world_ambiance = {
    Start = function(config)
        apply(normalize(config))
    end,
    Update = function(config)
        apply(normalize(config))
    end,
    Stop = function()
        if current or audioSceneStarted or next(appliedScenarioTypes) or next(appliedScenarioGroups) then
            restore()
        end
    end
}
