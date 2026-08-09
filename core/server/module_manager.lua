DexModuleManager = DexModuleManager or {}

local runtime = {}
local initialized = false

local function computeEffective(moduleKey, visiting)
    visiting = visiting or {}
    if visiting[moduleKey] then return false, 'dependency_cycle' end
    visiting[moduleKey] = true

    local row = DexConfigRepository.Get(moduleKey)
    local schema = DexSchemas[moduleKey]
    if not row or not schema then
        visiting[moduleKey] = nil
        return false, 'missing_module'
    end
    if not row.enabled then
        visiting[moduleKey] = nil
        return false, 'disabled'
    end

    for _, dependency in ipairs(schema.dependencies or {}) do
        local effective, reason = computeEffective(dependency, visiting)
        if not effective then
            visiting[moduleKey] = nil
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

local function entryChanged(entry, before)
    return not before
        or before.effective ~= entry.effective
        or before.enabled ~= entry.enabled
        or before.revision ~= entry.revision
end

local function rebuildRuntime(emitChanges)
    local previous = runtime
    local nextRuntime = {}
    local changes = {}

    for moduleKey in pairs(DexSchemas) do
        local entry = buildRuntimeEntry(moduleKey)
        nextRuntime[moduleKey] = entry

        local before = previous[moduleKey]
        if entryChanged(entry, before) then
            changes[#changes + 1] = {
                key = moduleKey,
                current = entry,
                previous = before
            }
        end
    end

    runtime = nextRuntime

    if emitChanges then
        for index = 1, #changes do
            local change = changes[index]
            TriggerEvent(
                'dex_smallresources:server:moduleChanged',
                change.key,
                DexUtils.DeepCopy(change.current),
                change.previous and DexUtils.DeepCopy(change.previous) or nil
            )
        end
    end

    return changes
end

function DexModuleManager.Initialize()
    rebuildRuntime(true)
    initialized = true

    -- Initial resource bootstrap is the one server-wide full snapshot.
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
    local changes = rebuildRuntime(true)

    -- Live edits patch only entries that changed. This keeps payload size stable
    -- as the compact resource gains more independent modules.
    for index = 1, #changes do
        local change = changes[index]
        TriggerClientEvent(
            'dex_smallresources:runtime:patch',
            -1,
            change.key,
            DexUtils.DeepCopy(change.current)
        )
    end

    return changes
end

function DexModuleManager.PushToPlayer(source)
    if not initialized then return end
    TriggerClientEvent('dex_smallresources:runtime:update', source, DexUtils.DeepCopy(runtime))
end

RegisterNetEvent('dex_smallresources:runtime:request', function()
    DexModuleManager.PushToPlayer(source)
end)
