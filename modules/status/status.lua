DexStatusObject = DexStatusObject or {}

function DexStatusObject.Create(name, defaultValue, color, visible, tickCallback, onChange)
    local self = {
        name = name,
        val = DexUtils.ClampRaw(defaultValue),
        default = DexUtils.ClampRaw(defaultValue),
        color = color or '#FFFFFF',
        visible = type(visible) == 'function' and visible or function() return true end,
        tickCallback = type(tickCallback) == 'function' and tickCallback or function() end
    }

    local function changed()
        if type(onChange) == 'function' then onChange(self) end
    end

    function self._set(key, value)
        self[key] = value
    end

    function self._get(key)
        return self[key]
    end

    function self.onTick()
        self.tickCallback(self)
    end

    function self.set(value)
        local nextValue = DexUtils.ClampRaw(value)
        if nextValue == self.val then return end
        self.val = nextValue
        changed()
    end

    function self.add(value)
        self.set(self.val + (tonumber(value) or 0))
    end

    function self.remove(value)
        self.set(self.val - (tonumber(value) or 0))
    end

    function self.getPercent()
        return DexUtils.RawToPercent(self.val)
    end

    return self
end

-- Upstream-compatible global constructor retained for resources that reference it directly.
function CreateStatus(name, defaultValue, color, visible, tickCallback)
    return DexStatusObject.Create(name, defaultValue, color, visible, tickCallback)
end
