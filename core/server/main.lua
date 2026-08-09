CreateThread(function()
    while GetResourceState('oxmysql') ~= 'started' do Wait(100) end

    local ok, errorMessage = pcall(function()
        DexConfigRepository.Initialize()
        DexModuleManager.Initialize()
    end)

    if not ok then
        print(('^1[dex_smallresources]^7 Startup failed: %s'):format(tostring(errorMessage)))
        return
    end

    print('^2[dex_smallresources]^7 Status/Needs + Stress + optimized compact World Control runtime initialized.')
end)

AddEventHandler('esx:playerLoaded', function(source)
    SetTimeout(500, function()
        if GetPlayerPing(source) > 0 then
            DexModuleManager.PushToPlayer(source)
        end
    end)
end)
