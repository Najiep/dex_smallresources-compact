DexModuleManager = DexModuleManager or {}

local runtime = {}
local initialized = false

local function computeEffective(moduleKey, visiting)
    visiting = visiting or {}
    if visiting[moduleKey] then return false, 'dependency_cycle' end
    visiting[moduleKey] = true

    local row = DexConfigRepository.Get(moduleKey)
    local schema = DexSchemas[moduleKey]
    if not row or not schema then return false, 'missing_module' end
    if not row.enabled then return false, 'disabled' end

    for _, dependency in ipairs(schema.dependencies or {}) do
        local effective, reason = computeEffective(dependency, visiting)
        if not effective then
            return false, ('dependency_%s_%s'):format(dependency, reason or 'disabled')
        end
    end

    visiting[moduleKey] = nil
    return true, nil
end

local function buildRuntimeEntry(moduleKey)
    local row = DexConfigRepository.Get(moduleKey)
    local effective, reason = computeEffective(moduleKey)
    return {
        key = moduleKey,
        enabled = row.enabled,
        effective = effective,
        reason = reason,
        revision = row.revision,
        config = row.config,
        updatedBy = row.updatedBy,
        updatedAt = row.updatedAt
    }
end

local function rebuildRuntime(emitChanges)
    local previous = runtime
    local nextRuntime = {}

    for moduleKey in pairs(DexSchemas) do
        nextRuntime[moduleKey] = buildRuntimeEntry(moduleKey)
    end

    runtime = nextRuntime

    if emitChanges then
        for moduleKey, entry in pairs(runtime) do
            local before = previous[moduleKey]
            local changed = not before
                or before.effective ~= entry.effective
                or before.enabled ~= entry.enabled
                or before.revision ~= entry.revision

            if changed then
                TriggerEvent('dex_smallresources:server:moduleChanged', moduleKey, DexUtils.DeepCopy(entry), before and DexUtils.DeepCopy(before) or nil)
            end
        end
    end
end

function DexModuleManager.Initialize()
    rebuildRuntime(true)
    initialized = true
    TriggerClientEvent('dex_smallresources:runtime:update', -1, DexUtils.DeepCopy(runtime))
end

function DexModuleManager.IsReady()
    return initialized
end

function DexModuleManager.IsEffective(moduleKey)
    return runtime[moduleKey] and runtime[moduleKey].effective == true or false
end

function DexModuleManager.Get(moduleKey)
    return runtime[moduleKey] and DexUtils.DeepCopy(runtime[moduleKey]) or nil
end

function DexModuleManager.GetAll()
    return DexUtils.DeepCopy(runtime)
end

function DexModuleManager.Reconcile()
    rebuildRuntime(true)
    TriggerClientEvent('dex_smallresources:runtime:update', -1, DexUtils.DeepCopy(runtime))
end

function DexModuleManager.PushToPlayer(source)
    if not initialized then return end
    TriggerClientEvent('dex_smallresources:runtime:update', source, DexUtils.DeepCopy(runtime))
end

RegisterNetEvent('dex_smallresources:runtime:request', function()
    DexModuleManager.PushToPlayer(source)
end)
