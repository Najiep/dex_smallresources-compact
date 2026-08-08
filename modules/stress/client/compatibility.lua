DexStressCompatibility = DexStressCompatibility or {}

function DexStressCompatibility.Mirror(percent, enabled)
    if not enabled then
        LocalPlayer.state:set('stress', 0, false)
        return
    end
    LocalPlayer.state:set('stress', math.floor(DexUtils.Clamp(percent, 0, 100) + 0.5), false)
end

function DexStressCompatibility.Reset()
    LocalPlayer.state:set('stress', 0, false)
end
