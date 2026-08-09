DexWorldComponents = DexWorldComponents or {}

local hideAmmo = false
local components = {}
local componentCount = 0

local function compile(config)
    hideAmmo = config.hideAmmo == true

    local source = type(config.components) == 'table' and config.components or {}
    local nextComponents = {}
    for index = 1, #source do
        nextComponents[#nextComponents + 1] = source[index]
    end

    components = nextComponents
    componentCount = #nextComponents
end

local function frame()
    if hideAmmo then
        DisplayAmmoThisFrame(false)
    end

    local current = components
    for index = 1, componentCount do
        HideHudComponentThisFrame(current[index])
    end
end

DexWorldComponents.world_hud = {
    Start = function(config)
        compile(config or {})
        DexWorldFrame.Register('world_hud', frame)
    end,
    Update = function(config)
        compile(config or {})
    end,
    Stop = function()
        hideAmmo = false
        components = {}
        componentCount = 0
        DexWorldFrame.Unregister('world_hud')
    end
}
