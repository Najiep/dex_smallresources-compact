DexSchemas = DexSchemas or {}

DexSchemas.status = {
    key = 'status',
    label = 'Status & Needs',
    description = 'ESX status compatibility plus Dex-owned hunger/thirst defaults, decay and zero-needs damage.',
    defaultEnabled = true,
    dependencies = {},
    ui = { order = 0 },
    tabs = {
        { key = 'needs', label = 'Needs', sections = { 'Hunger', 'Thirst', 'Needs Decay' } },
        { key = 'damage', label = 'Damage', sections = { 'Needs Damage', 'Starvation', 'Dehydration' } },
        { key = 'runtime', label = 'Runtime', sections = { 'Runtime', 'Compatibility' } },
        { key = 'advanced', label = 'Advanced', sections = { 'Validation', 'Diagnostics' } }
    },
    notes = {
        {
            title = 'One owner for needs',
            text = 'Dex owns hunger/thirst defaults and decay. esx_basicneeds can still use the normal esx_status:add API for food/drink, but its duplicate hunger/thirst tick callbacks are not attached.'
        },
        {
            title = 'Default ESX API',
            text = 'registerStatus, set, add, remove, getStatus, getAllStatus and onTick remain available. StatusMax stays fixed at 1,000,000.'
        },
        {
            title = 'Damage conflict safety',
            text = 'Damage Owner = Auto avoids double damage when the official esx_basicneeds client is running. Use Dex only if another resource is not already damaging empty needs.'
        }
    },
    fields = {
        {
            path = 'needs.hunger.enabled', section = 'Hunger', label = 'Hunger gameplay enabled',
            description = 'Keep the built-in hunger status active and allow Dex decay when the decay engine is enabled.',
            type = 'boolean', default = true
        },
        {
            path = 'needs.hunger.defaultPercent', section = 'Hunger', label = 'Default hunger',
            description = 'Starting value used only when the player has no saved hunger entry.',
            type = 'number', default = 100, min = 0, max = 100, step = 1, suffix = '%'
        },
        {
            path = 'needs.hunger.decayPercent', section = 'Hunger', label = 'Hunger decay',
            description = 'Percentage removed each needs decay interval.',
            type = 'number', default = 1, min = 0, max = 100, step = 0.1, suffix = '%'
        },
        {
            path = 'needs.thirst.enabled', section = 'Thirst', label = 'Thirst gameplay enabled',
            description = 'Keep the built-in thirst status active and allow Dex decay when the decay engine is enabled.',
            type = 'boolean', default = true
        },
        {
            path = 'needs.thirst.defaultPercent', section = 'Thirst', label = 'Default thirst',
            description = 'Starting value used only when the player has no saved thirst entry.',
            type = 'number', default = 100, min = 0, max = 100, step = 1, suffix = '%'
        },
        {
            path = 'needs.thirst.decayPercent', section = 'Thirst', label = 'Thirst decay',
            description = 'Percentage removed each needs decay interval.',
            type = 'number', default = 1, min = 0, max = 100, step = 0.1, suffix = '%'
        },
        {
            path = 'needs.decay.enabled', section = 'Needs Decay', label = 'Decay engine enabled',
            description = 'Run one dedicated decay loop for hunger and thirst. Built-in status tick callbacks remain no-op to prevent double decay.',
            type = 'boolean', default = true
        },
        {
            path = 'needs.decay.intervalSeconds', section = 'Needs Decay', label = 'Decay interval',
            description = 'How often Dex removes the configured hunger/thirst percentages.',
            type = 'integer', default = 60, min = 1, max = 3600, step = 1, suffix = 'sec'
        },

        {
            path = 'damage.enabled', section = 'Needs Damage', label = 'Zero-needs damage enabled',
            description = 'Allow health damage when hunger and/or thirst reaches zero.',
            type = 'boolean', default = true
        },
        {
            path = 'damage.owner', section = 'Needs Damage', label = 'Damage owner',
            description = 'Auto uses external esx_basicneeds damage when that resource is running; Dex makes this module authoritative and suppresses BasicNeeds exact-zero tick damage; External disables Dex damage.',
            type = 'enum', default = 'auto', options = { 'auto', 'dex', 'external' }
        },
        {
            path = 'damage.intervalSeconds', section = 'Needs Damage', label = 'Damage interval',
            description = 'How often Dex checks and applies starvation/dehydration damage when Dex owns damage.',
            type = 'integer', default = 10, min = 1, max = 300, step = 1, suffix = 'sec'
        },
        {
            path = 'damage.stack', section = 'Needs Damage', label = 'Stack starvation + dehydration',
            description = 'When enabled, both damage amounts apply if both hunger and thirst are empty. When disabled, only the larger amount applies.',
            type = 'boolean', default = true
        },
        {
            path = 'damage.starvation.enabled', section = 'Starvation', label = 'Starvation damage',
            type = 'boolean', default = true
        },
        {
            path = 'damage.starvation.amount', section = 'Starvation', label = 'Starvation amount',
            description = 'Health damage applied per damage interval while hunger is empty and Dex owns damage.',
            type = 'integer', default = 5, min = 0, max = 100, step = 1, suffix = 'HP'
        },
        {
            path = 'damage.dehydration.enabled', section = 'Dehydration', label = 'Dehydration damage',
            type = 'boolean', default = true
        },
        {
            path = 'damage.dehydration.amount', section = 'Dehydration', label = 'Dehydration amount',
            description = 'Health damage applied per damage interval while thirst is empty and Dex owns damage.',
            type = 'integer', default = 5, min = 0, max = 100, step = 1, suffix = 'HP'
        },

        {
            path = 'tickInterval', section = 'Runtime', label = 'Status tick interval',
            description = 'How often status tick callbacks and esx_status:onTick are executed.',
            type = 'integer', default = 1000, min = 250, max = 10000, step = 50, suffix = 'ms'
        },
        {
            path = 'updateInterval', section = 'Runtime', label = 'Server sync interval',
            description = 'How often the normal esx_status client snapshot is synchronized to xPlayer.status.',
            type = 'integer', default = 30000, min = 5000, max = 300000, step = 1000, suffix = 'ms'
        },
        {
            path = 'mirrorStateBags', section = 'Compatibility', label = 'Mirror HUD state bags',
            description = 'Mirror hunger, thirst and stress as 0-100 values for HUDs that read LocalPlayer.state. esx_status remains authoritative.',
            type = 'boolean', default = true
        },

        {
            path = 'maxStatuses', section = 'Validation', label = 'Maximum statuses',
            description = 'Maximum number of entries accepted in one client synchronization payload.',
            type = 'integer', default = 64, min = 8, max = 128, step = 1
        },
        {
            path = 'maxPayloadBytes', section = 'Validation', label = 'Maximum payload size',
            description = 'Maximum JSON payload size accepted by the server status sync boundary.',
            type = 'integer', default = 65536, min = 4096, max = 262144, step = 1024, suffix = 'bytes'
        },
        {
            path = 'debug', section = 'Diagnostics', label = 'Debug logging',
            description = 'Print load, registration, mutation, decay, damage-owner and validation diagnostics.',
            type = 'boolean', default = false
        }
    }
}
