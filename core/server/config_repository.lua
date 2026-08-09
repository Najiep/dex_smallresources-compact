DexConfigRepository = DexConfigRepository or {}

local modulesTable = Config.Database.modulesTable
local auditTable = Config.Database.auditTable
local cache = {}

local function debugPrint(message, ...)
    local status = cache.status
    if status and status.config and status.config.debug then
        print(('[dex_smallresources] ' .. message):format(...))
    end
end

local function defaultConfig(schema)
    local result = {}
    for _, field in ipairs(schema.fields) do
        DexUtils.SetPath(result, field.path, DexUtils.DeepCopy(field.default))
    end
    return result
end

local function validateJsonField(field, value)
    if type(value) ~= 'table' then
        return false, ('%s must be a JSON object/array'):format(field.label)
    end

    if field.validator == 'jobModifiers' then
        local output = {}
        local count = 0
        for jobName, multiplier in pairs(value) do
            count = count + 1
            if count > 32 then return false, 'Job modifiers cannot contain more than 32 jobs' end
            if type(jobName) ~= 'string' or not jobName:match('^[%w_%-]+$') or #jobName > 64 then
                return false, 'Job modifier names must be simple ESX job names'
            end
            multiplier = tonumber(multiplier)
            if not multiplier or multiplier < 0 or multiplier > 2 then
                return false, ('Job modifier %s must be between 0.0 and 2.0'):format(jobName)
            end
            output[jobName] = multiplier
        end
        return true, output
    end

    if field.validator == 'stringArray' then
        local output = {}
        if #value > 64 then return false, 'List cannot contain more than 64 entries' end
        for index = 1, #value do
            local item = value[index]
            if type(item) ~= 'string' or item == '' or #item > 64 then
                return false, ('List entry %d must be a non-empty string'):format(index)
            end
            output[#output + 1] = item:upper()
        end
        return true, output
    end

    if field.validator == 'controlIds' or field.validator == 'hudComponents' then
        local output, seen = {}, {}
        local maximumItems = field.validator == 'hudComponents' and 32 or 96
        local maximumValue = field.validator == 'hudComponents' and 22 or 360

        if #value > maximumItems then
            return false, ('%s cannot contain more than %d entries'):format(field.label, maximumItems)
        end

        for index = 1, #value do
            local item = tonumber(value[index])
            if not item or item % 1 ~= 0 or item < 0 or item > maximumValue then
                return false, ('%s entry %d must be an integer from 0 to %d'):format(field.label, index, maximumValue)
            end

            item = math.floor(item)
            if field.validator == 'hudComponents' and item == 14 then
                return false, 'HUD component 14 is reserved for the World · Reticle module'
            end

            if not seen[item] then
                seen[item] = true
                output[#output + 1] = item
            end
        end

        return true, output
    end

    if field.validator == 'pickupNames' then
        local output, seen = {}, {}
        if #value > 128 then return false, field.label .. ' cannot contain more than 128 entries' end

        for index = 1, #value do
            local item = value[index]
            if type(item) ~= 'string' then
                return false, ('%s entry %d must be text'):format(field.label, index)
            end

            item = item:gsub('^%s+', ''):gsub('%s+$', ''):upper()
            if item == '' or #item > 96 or item:find('[%z\r\n]') then
                return false, ('%s entry %d must be a non-empty single-line pickup name up to 96 characters'):format(field.label, index)
            end
            if item:sub(1, 7) ~= 'PICKUP_' or not item:match('^[%w_]+$') then
                return false, ('%s entry %d must be a GTA pickup name such as PICKUP_WEAPON_PISTOL'):format(field.label, index)
            end

            if not seen[item] then
                seen[item] = true
                output[#output + 1] = item
            end
        end

        return true, output
    end

    if field.validator == 'scenarioNames' then
        local output, seen = {}, {}
        if #value > 64 then return false, field.label .. ' cannot contain more than 64 entries' end

        for index = 1, #value do
            local item = value[index]
            if type(item) ~= 'string' then
                return false, ('%s entry %d must be text'):format(field.label, index)
            end

            item = item:gsub('^%s+', ''):gsub('%s+$', '')
            if item == '' or #item > 96 or item:find('[%z\r\n]') then
                return false, ('%s entry %d must be a non-empty single-line name up to 96 characters'):format(field.label, index)
            end

            if not seen[item] then
                seen[item] = true
                output[#output + 1] = item
            end
        end

        return true, output
    end

    return true, DexUtils.DeepCopy(value)
end

local function validateField(field, value)
    if field.type == 'boolean' then
        if type(value) ~= 'boolean' then return false, field.label .. ' must be true or false' end
        return true, value
    end

    if field.type == 'integer' or field.type == 'number' then
        local number = tonumber(value)
        if not number then return false, field.label .. ' must be a number' end
        if field.type == 'integer' then number = math.floor(number + 0.5) end
        if field.min ~= nil and number < field.min then
            return false, ('%s must be at least %s'):format(field.label, field.min)
        end
        if field.max ~= nil and number > field.max then
            return false, ('%s must be at most %s'):format(field.label, field.max)
        end
        return true, number
    end

    if field.type == 'enum' then
        if type(value) ~= 'string' then return false, field.label .. ' must be a valid option' end
        for _, option in ipairs(field.options or {}) do
            if value == option then return true, value end
        end
        return false, field.label .. ' contains an unsupported option'
    end

    if field.type == 'text' then
        if type(value) ~= 'string' then return false, field.label .. ' must be text' end
        value = value:gsub('^%s+', ''):gsub('%s+$', '')
        if value == '' then return false, field.label .. ' cannot be empty' end
        if #value > (field.maxLength or 96) then
            return false, ('%s is too long'):format(field.label)
        end
        if value:find('[%z\r\n]') then return false, field.label .. ' contains unsupported characters' end
        return true, value
    end

    if field.type == 'json' then
        return validateJsonField(field, value)
    end

    return false, 'Unsupported schema field type: ' .. tostring(field.type)
end

local function crossValidate(moduleKey, config)
    local errors = {}
    if moduleKey == 'stress' then
        local sources = config.sources or {}
        local shooting = sources.shooting or {}
        local speeding = sources.speeding or {}
        local effects = config.effects or {}
        local blur = effects.blur or {}
        local timecycle = effects.timecycle or {}
        local shake = effects.shake or {}
        local stumble = effects.stumble or {}

        if (shooting.minGain or 0) > (shooting.maxGain or 0) then
            errors[#errors + 1] = 'Shooting minimum gain cannot exceed maximum gain'
        end
        if (speeding.minGain or 0) > (speeding.maxGain or 0) then
            errors[#errors + 1] = 'Speeding minimum gain cannot exceed maximum gain'
        end
        if (effects.mediumThreshold or 0) >= (effects.highThreshold or 0) then
            errors[#errors + 1] = 'Medium effect threshold must be below high threshold'
        end
        if (effects.highThreshold or 0) >= (effects.extremeThreshold or 0) then
            errors[#errors + 1] = 'High effect threshold must be below extreme threshold'
        end
        if (effects.minimumInterval or 0) > (effects.maximumInterval or 0) then
            errors[#errors + 1] = 'Minimum effect interval cannot exceed maximum interval'
        end
        if (blur.minDuration or 0) > (blur.maxDuration or 0) then
            errors[#errors + 1] = 'Screen blur minimum duration cannot exceed maximum duration'
        end
        if (timecycle.minStrength or 0) > (timecycle.maxStrength or 0) then
            errors[#errors + 1] = 'Screen shader minimum strength cannot exceed maximum strength'
        end
        if (shake.minAmplitude or 0) > (shake.maxAmplitude or 0) then
            errors[#errors + 1] = 'Camera shake minimum amplitude cannot exceed maximum amplitude'
        end
        if (stumble.durationMin or 0) > (stumble.durationMax or 0) then
            errors[#errors + 1] = 'Stumble minimum duration cannot exceed maximum duration'
        end
        if (stumble.minDelay or 0) > (stumble.maxDelay or 0) then
            errors[#errors + 1] = 'Stumble minimum delay cannot exceed maximum delay'
        end
    end
    return errors
end

function DexConfigRepository.GetDefaults(moduleKey)
    local schema = DexSchemas[moduleKey]
    if not schema then return nil end
    return defaultConfig(schema)
end

function DexConfigRepository.ValidateConfig(moduleKey, candidate, strict)
    local schema = DexSchemas[moduleKey]
    if not schema then return nil, { 'Unknown module' } end
    candidate = type(candidate) == 'table' and candidate or {}

    local normalized = {}
    local errors = {}

    for _, field in ipairs(schema.fields) do
        local value = DexUtils.GetPath(candidate, field.path)
        if value == nil then
            value = DexUtils.DeepCopy(field.default)
        end

        local ok, validated = validateField(field, value)
        if ok then
            DexUtils.SetPath(normalized, field.path, validated)
        elseif strict then
            errors[#errors + 1] = validated
        else
            DexUtils.SetPath(normalized, field.path, DexUtils.DeepCopy(field.default))
        end
    end

    if #errors == 0 then
        local crossErrors = crossValidate(moduleKey, normalized)
        for _, errorMessage in ipairs(crossErrors) do errors[#errors + 1] = errorMessage end
    end

    if #errors > 0 then return nil, errors end
    return normalized, {}
end

local function ensureTables()
    MySQL.query.await(([=[
        CREATE TABLE IF NOT EXISTS `%s` (
            `module_key` VARCHAR(32) NOT NULL,
            `enabled` TINYINT(1) NOT NULL DEFAULT 1,
            `config` LONGTEXT NOT NULL,
            `revision` INT UNSIGNED NOT NULL DEFAULT 1,
            `updated_by` VARCHAR(100) NULL,
            `created_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
            `updated_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
            PRIMARY KEY (`module_key`)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
    ]=]):format(modulesTable))

    MySQL.query.await(([=[
        CREATE TABLE IF NOT EXISTS `%s` (
            `id` BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
            `module_key` VARCHAR(32) NOT NULL,
            `action` VARCHAR(32) NOT NULL,
            `old_enabled` TINYINT(1) NULL,
            `new_enabled` TINYINT(1) NULL,
            `old_config` LONGTEXT NULL,
            `new_config` LONGTEXT NULL,
            `changed_by` VARCHAR(100) NULL,
            `created_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
            PRIMARY KEY (`id`),
            INDEX `idx_dex_module` (`module_key`),
            INDEX `idx_dex_created_at` (`created_at`)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
    ]=]):format(auditTable))
end

local function ensureUsersStatusColumn()
    local ok, result = pcall(function()
        return MySQL.query.await("SHOW COLUMNS FROM `users` LIKE 'status'")
    end)

    if not ok then
        print('^1[dex_smallresources]^7 Unable to inspect users.status. Verify the ESX users table exists.')
        return false
    end

    if result and #result > 0 then return true end

    local alterOk, alterError = pcall(function()
        MySQL.query.await('ALTER TABLE `users` ADD COLUMN `status` LONGTEXT NULL')
    end)

    if not alterOk then
        print(('^1[dex_smallresources]^7 Failed to create users.status: %s'):format(tostring(alterError)))
        return false
    end

    print('^2[dex_smallresources]^7 Created missing ESX users.status column.')
    return true
end

local function decodeStoredConfig(moduleKey, encoded)
    local decoded = {}
    if type(encoded) == 'string' and encoded ~= '' then
        local ok, value = pcall(json.decode, encoded)
        if ok and type(value) == 'table' then decoded = value end
    end
    local normalized = DexConfigRepository.ValidateConfig(moduleKey, decoded, false)
    return normalized or DexConfigRepository.GetDefaults(moduleKey)
end

local function seedMissingRows(rowsByKey)
    for moduleKey, schema in pairs(DexSchemas) do
        if not rowsByKey[moduleKey] then
            local config = defaultConfig(schema)
            MySQL.insert.await(
                ('INSERT INTO `%s` (`module_key`, `enabled`, `config`, `revision`, `updated_by`) VALUES (?, ?, ?, 1, ?)'):format(modulesTable),
                { moduleKey, schema.defaultEnabled and 1 or 0, json.encode(config), 'bootstrap' }
            )
        end
    end
end

function DexConfigRepository.Initialize()
    ensureTables()
    ensureUsersStatusColumn()

    local rows = MySQL.query.await(('SELECT `module_key`, `enabled`, `config`, `revision`, `updated_by`, `updated_at` FROM `%s`'):format(modulesTable)) or {}
    local rowsByKey = {}
    for _, row in ipairs(rows) do rowsByKey[row.module_key] = row end

    seedMissingRows(rowsByKey)
    rows = MySQL.query.await(('SELECT `module_key`, `enabled`, `config`, `revision`, `updated_by`, `updated_at` FROM `%s`'):format(modulesTable)) or {}

    cache = {}
    for _, row in ipairs(rows) do
        if DexSchemas[row.module_key] then
            cache[row.module_key] = {
                key = row.module_key,
                enabled = row.enabled == 1 or row.enabled == true,
                config = decodeStoredConfig(row.module_key, row.config),
                revision = tonumber(row.revision) or 1,
                updatedBy = row.updated_by,
                updatedAt = row.updated_at
            }
        end
    end

    print(('^2[dex_smallresources]^7 Loaded %d database-backed modules.'):format(DexUtils.TableCount(cache)))
    return true
end

function DexConfigRepository.Get(moduleKey)
    local row = cache[moduleKey]
    return row and DexUtils.DeepCopy(row) or nil
end

function DexConfigRepository.GetAll()
    return DexUtils.DeepCopy(cache)
end

function DexConfigRepository.GetSchema(moduleKey)
    return DexSchemas[moduleKey] and DexUtils.DeepCopy(DexSchemas[moduleKey]) or nil
end

function DexConfigRepository.GetSchemas()
    return DexUtils.DeepCopy(DexSchemas)
end

function DexConfigRepository.UpdateModule(moduleKey, enabled, candidateConfig, expectedRevision, changedBy)
    local current = cache[moduleKey]
    if not current then return nil, 'unknown_module' end
    if type(enabled) ~= 'boolean' then return nil, 'enabled_must_be_boolean' end

    expectedRevision = tonumber(expectedRevision)
    if not expectedRevision or expectedRevision ~= current.revision then
        return nil, 'revision_conflict'
    end

    local normalized, errors = DexConfigRepository.ValidateConfig(moduleKey, candidateConfig, true)
    if not normalized then
        return nil, 'validation_failed', errors
    end

    local newRevision = current.revision + 1
    local newConfigJson = json.encode(normalized)
    local affected = MySQL.update.await(
        ('UPDATE `%s` SET `enabled` = ?, `config` = ?, `revision` = ?, `updated_by` = ? WHERE `module_key` = ? AND `revision` = ?'):format(modulesTable),
        { enabled and 1 or 0, newConfigJson, newRevision, changedBy, moduleKey, current.revision }
    )

    if affected ~= 1 then
        return nil, 'revision_conflict'
    end

    local auditOk, auditError = pcall(function()
        MySQL.insert.await(
            ('INSERT INTO `%s` (`module_key`, `action`, `old_enabled`, `new_enabled`, `old_config`, `new_config`, `changed_by`) VALUES (?, ?, ?, ?, ?, ?, ?)'):format(auditTable),
            {
                moduleKey,
                'update',
                current.enabled and 1 or 0,
                enabled and 1 or 0,
                json.encode(current.config),
                newConfigJson,
                changedBy
            }
        )
    end)

    if not auditOk then
        print(('^3[dex_smallresources]^7 Module updated but audit insert failed: %s'):format(tostring(auditError)))
    end

    cache[moduleKey] = {
        key = moduleKey,
        enabled = enabled,
        config = normalized,
        revision = newRevision,
        updatedBy = changedBy,
        updatedAt = os.date('!%Y-%m-%d %H:%M:%S')
    }

    debugPrint('Updated module %s to revision %d', moduleKey, newRevision)
    return DexUtils.DeepCopy(cache[moduleKey])
end

function DexConfigRepository.GetAudit(limit)
    limit = math.floor(DexUtils.Clamp(limit or Config.AuditLimit, 1, 200))
    local rows = MySQL.query.await(
        ('SELECT `id`, `module_key`, `action`, `old_enabled`, `new_enabled`, `old_config`, `new_config`, `changed_by`, `created_at` FROM `%s` ORDER BY `id` DESC LIMIT %d'):format(auditTable, limit)
    ) or {}

    for _, row in ipairs(rows) do
        for _, key in ipairs({ 'old_config', 'new_config' }) do
            if type(row[key]) == 'string' and row[key] ~= '' then
                local ok, decoded = pcall(json.decode, row[key])
                row[key] = ok and decoded or nil
            end
        end
    end
    return rows
end
