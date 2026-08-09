-- Kept intentionally aligned with the upstream ESX Status object contract.
-- Do not add Dex-specific persistence, state-bag or module logic here.
function CreateStatus(name, default, color, visible, tickCallback)
    local self = {}

    self.val = default
    self.name = name
    self.default = default
    self.color = color
    self.visible = visible
    self.tickCallback = tickCallback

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
        self.val = value
    end

    function self.add(value)
        if self.val + value > Config.StatusMax then
            self.val = Config.StatusMax
        else
            self.val = self.val + value
        end
    end

    function self.remove(value)
        if self.val - value < 0 then
            self.val = 0
        else
            self.val = self.val - value
        end
    end

    function self.getPercent()
        return (self.val / Config.StatusMax) * 100
    end

    return self
end
