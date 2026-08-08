local function isAdmin(source)
    return source == 0 or IsPlayerAceAllowed(source, Config.AdminAce)
end

local function adminIdentity(source)
    if source == 0 then return 'console' end
    local player = ESX.GetPlayerFromId(source)
    if player then
        local identifier = player.getIdentifier and player.getIdentifier() or player.identifier
        local name = player.getName and player.getName() or GetPlayerName(source)
        return ('%s (%s)'):format(name or 'unknown', identifier or 'unknown')
    end
    return GetPlayerName(source) or ('source:%s'):format(source)
end

local function buildAdminSnapshot()
    return {
        modules = DexModuleManager.GetAll(),
        schemas = DexConfigRepository.GetSchemas(),
        audit = DexConfigRepository.GetAudit(Config.AuditLimit),
        statusMax = Config.StatusMax
    }
end

ESX.RegisterServerCallback('dex_smallresources:admin:getSnapshot', function(source, callback)
    if not isAdmin(source) then
        callback({ ok = false, error = 'unauthorized' })
        return
    end

    callback({ ok = true, snapshot = buildAdminSnapshot() })
end)

ESX.RegisterServerCallback('dex_smallresources:admin:saveModule', function(source, callback, payload)
    if not isAdmin(source) then
        callback({ ok = false, error = 'unauthorized' })
        return
    end

    if type(payload) ~= 'table' or type(payload.moduleKey) ~= 'string' then
        callback({ ok = false, error = 'invalid_payload' })
        return
    end

    local result, errorCode, errors = DexConfigRepository.UpdateModule(
        payload.moduleKey,
        payload.enabled,
        payload.config,
        payload.revision,
        adminIdentity(source)
    )

    if not result then
        callback({ ok = false, error = errorCode, errors = errors })
        return
    end

    DexModuleManager.Reconcile()
    callback({ ok = true, snapshot = buildAdminSnapshot() })
end)
