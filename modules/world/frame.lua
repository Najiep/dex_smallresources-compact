DexWorldFrame = DexWorldFrame or {}

local handlers = {}
local packed = {}
local packedCount = 0
local running = false
local generation = 0

local function rebuildPacked()
    local nextPacked = {}
    for _, callback in pairs(handlers) do
        nextPacked[#nextPacked + 1] = callback
    end
    packed = nextPacked
    packedCount = #nextPacked
end

local function ensureThread()
    if running or packedCount == 0 then return end

    running = true
    generation = generation + 1
    local token = generation

    CreateThread(function()
        while token == generation and packedCount > 0 do
            -- Packed callbacks avoid a hash-table pairs traversal on every frame.
            local callbacks = packed
            local count = packedCount
            for index = 1, count do
                callbacks[index]()
            end
            Wait(0)
        end

        if token == generation then
            running = false
        end
    end)
end

function DexWorldFrame.Register(key, callback)
    if type(key) ~= 'string' or type(callback) ~= 'function' then return false end
    if handlers[key] == callback then return true end

    handlers[key] = callback
    rebuildPacked()
    ensureThread()
    return true
end

function DexWorldFrame.Unregister(key)
    if handlers[key] == nil then return end

    handlers[key] = nil
    rebuildPacked()

    if packedCount == 0 then
        generation = generation + 1
        running = false
    end
end

function DexWorldFrame.Clear()
    handlers = {}
    packed = {}
    packedCount = 0
    generation = generation + 1
    running = false
end

function DexWorldFrame.Count()
    return packedCount
end
