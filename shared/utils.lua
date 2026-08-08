DexUtils = DexUtils or {}

function DexUtils.DeepCopy(value)
    if type(value) ~= 'table' then return value end
    local copy = {}
    for key, item in pairs(value) do
        copy[DexUtils.DeepCopy(key)] = DexUtils.DeepCopy(item)
    end
    return copy
end

function DexUtils.Clamp(value, minimum, maximum)
    value = tonumber(value) or minimum or 0
    if minimum ~= nil and value < minimum then value = minimum end
    if maximum ~= nil and value > maximum then value = maximum end
    return value
end

function DexUtils.NormalizeStatusName(name)
    if type(name) ~= 'string' then return nil end
    name = name:lower():gsub('^%s+', ''):gsub('%s+$', '')
    if name == '' or #name > 64 then return nil end
    if not name:match('^[%w_%-]+$') then return nil end
    return name
end

function DexUtils.RawToPercent(raw)
    return DexUtils.Clamp((tonumber(raw) or 0) / Config.StatusMax * 100.0, 0.0, 100.0)
end

function DexUtils.PercentToRaw(percent)
    percent = DexUtils.Clamp(percent, 0.0, 100.0)
    return math.floor((percent / 100.0) * Config.StatusMax + 0.5)
end

function DexUtils.ClampRaw(raw)
    return math.floor(DexUtils.Clamp(raw, 0, Config.StatusMax) + 0.5)
end

local function splitPath(path)
    local parts = {}
    for part in tostring(path):gmatch('[^.]+') do
        parts[#parts + 1] = part
    end
    return parts
end

function DexUtils.GetPath(root, path)
    local value = root
    for _, part in ipairs(splitPath(path)) do
        if type(value) ~= 'table' then return nil end
        value = value[part]
    end
    return value
end

function DexUtils.SetPath(root, path, value)
    local parts = splitPath(path)
    local cursor = root
    for index = 1, #parts - 1 do
        local part = parts[index]
        if type(cursor[part]) ~= 'table' then cursor[part] = {} end
        cursor = cursor[part]
    end
    cursor[parts[#parts]] = value
end

function DexUtils.TableCount(value)
    local count = 0
    if type(value) ~= 'table' then return count end
    for _ in pairs(value) do count = count + 1 end
    return count
end
