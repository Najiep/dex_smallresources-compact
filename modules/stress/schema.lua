DexSchemas = DexSchemas or {}

DexSchemas.stress = {
    key = 'stress',
    label = 'Stress System',
    description = 'ESX-status-backed stress generation, effects and compatibility APIs.',
    defaultEnabled = true,
    dependencies = { 'status' },
    fields = {
        { path = 'mirrorStateBag', section = 'General', label = 'Local state-bag mirror', type = 'boolean', default = true,
          description = 'Expose LocalPlayer.state.stress as a 0-100 compatibility mirror.' },
        { path = 'jobModifiers', section = 'General', label = 'Job modifiers', type = 'json', default = { police = 0.5, ambulance = 0.75 },
          description = 'JSON object of ESX job names to stress multipliers from 0.0 to 2.0.', validator = 'jobModifiers' },

        { path = 'sources.shooting.enabled', section = 'Shooting', label = 'Enabled', type = 'boolean', default = true },
        { path = 'sources.shooting.chance', section = 'Shooting', label = 'Chance per shot', type = 'number', default = 0.30, min = 0.0, max = 1.0, step = 0.05 },
        { path = 'sources.shooting.minGain', section = 'Shooting', label = 'Minimum stress gain', type = 'number', default = 1, min = 0, max = 25, step = 0.5, suffix = '%' },
        { path = 'sources.shooting.maxGain', section = 'Shooting', label = 'Maximum stress gain', type = 'number', default = 3, min = 0, max = 25, step = 0.5, suffix = '%' },
        { path = 'sources.shooting.cooldown', section = 'Shooting', label = 'Cooldown', type = 'integer', default = 750, min = 100, max = 10000, step = 50, suffix = 'ms' },
        { path = 'sources.shooting.ignoreSilenced', section = 'Shooting', label = 'Ignore silenced shots', type = 'boolean', default = true },
        { path = 'sources.shooting.ignoredWeapons', section = 'Shooting', label = 'Ignored weapons', type = 'json',
          default = { 'WEAPON_PETROLCAN', 'WEAPON_HAZARDCAN', 'WEAPON_FIREEXTINGUISHER' },
          description = 'JSON array of weapon names that should never generate shooting stress.', validator = 'stringArray' },

        { path = 'sources.speeding.enabled', section = 'Speeding', label = 'Enabled', type = 'boolean', default = true },
        { path = 'sources.speeding.unit', section = 'Speeding', label = 'Speed unit', type = 'enum', default = 'kmh', options = { 'kmh', 'mph' } },
        { path = 'sources.speeding.threshold', section = 'Speeding', label = 'Speed threshold', type = 'number', default = 130, min = 20, max = 400, step = 5 },
        { path = 'sources.speeding.seatbeltAware', section = 'Speeding', label = 'Seatbelt-aware threshold', type = 'boolean', default = true },
        { path = 'sources.speeding.seatbeltThreshold', section = 'Speeding', label = 'Buckled threshold', type = 'number', default = 160, min = 20, max = 400, step = 5 },
        { path = 'sources.speeding.minGain', section = 'Speeding', label = 'Minimum stress gain', type = 'number', default = 1, min = 0, max = 20, step = 0.5, suffix = '%' },
        { path = 'sources.speeding.maxGain', section = 'Speeding', label = 'Maximum stress gain', type = 'number', default = 2, min = 0, max = 20, step = 0.5, suffix = '%' },
        { path = 'sources.speeding.cooldown', section = 'Speeding', label = 'Cooldown', type = 'integer', default = 3000, min = 500, max = 30000, step = 250, suffix = 'ms' },

        { path = 'sources.crash.enabled', section = 'Vehicle Crash', label = 'Enabled', type = 'boolean', default = true },
        { path = 'sources.crash.minimumDamage', section = 'Vehicle Crash', label = 'Minimum body-health loss', type = 'number', default = 75, min = 1, max = 500, step = 5 },
        { path = 'sources.crash.multiplier', section = 'Vehicle Crash', label = 'Damage multiplier', type = 'number', default = 0.025, min = 0, max = 1, step = 0.005 },
        { path = 'sources.crash.maximumGain', section = 'Vehicle Crash', label = 'Maximum stress gain', type = 'number', default = 15, min = 0, max = 50, step = 1, suffix = '%' },
        { path = 'sources.crash.cooldown', section = 'Vehicle Crash', label = 'Cooldown', type = 'integer', default = 3000, min = 500, max = 30000, step = 250, suffix = 'ms' },

        { path = 'sources.damage.enabled', section = 'Player Damage', label = 'Enabled', type = 'boolean', default = true },
        { path = 'sources.damage.minimumDamage', section = 'Player Damage', label = 'Minimum health loss', type = 'number', default = 5, min = 1, max = 100, step = 1 },
        { path = 'sources.damage.multiplier', section = 'Player Damage', label = 'Damage multiplier', type = 'number', default = 0.20, min = 0, max = 2, step = 0.05 },
        { path = 'sources.damage.maximumGain', section = 'Player Damage', label = 'Maximum stress gain', type = 'number', default = 10, min = 0, max = 50, step = 1, suffix = '%' },
        { path = 'sources.damage.cooldown', section = 'Player Damage', label = 'Cooldown', type = 'integer', default = 1500, min = 250, max = 30000, step = 250, suffix = 'ms' },

        { path = 'sources.melee.enabled', section = 'Melee', label = 'Enabled', type = 'boolean', default = true },
        { path = 'sources.melee.gain', section = 'Melee', label = 'Stress gain', type = 'number', default = 2, min = 0, max = 25, step = 0.5, suffix = '%' },
        { path = 'sources.melee.cooldown', section = 'Melee', label = 'Cooldown', type = 'integer', default = 4000, min = 500, max = 30000, step = 250, suffix = 'ms' },

        { path = 'sources.lowHealth.enabled', section = 'Low Health', label = 'Enabled', type = 'boolean', default = true },
        { path = 'sources.lowHealth.threshold', section = 'Low Health', label = 'Health threshold', type = 'integer', default = 140, min = 101, max = 199, step = 1 },
        { path = 'sources.lowHealth.gain', section = 'Low Health', label = 'Stress gain', type = 'number', default = 1, min = 0, max = 20, step = 0.5, suffix = '%' },
        { path = 'sources.lowHealth.interval', section = 'Low Health', label = 'Interval', type = 'integer', default = 15000, min = 1000, max = 120000, step = 1000, suffix = 'ms' },

        { path = 'sources.freefall.enabled', section = 'Freefall', label = 'Enabled', type = 'boolean', default = true },
        { path = 'sources.freefall.gain', section = 'Freefall', label = 'Stress gain', type = 'number', default = 4, min = 0, max = 25, step = 0.5, suffix = '%' },
        { path = 'sources.freefall.minimumDuration', section = 'Freefall', label = 'Minimum fall duration', type = 'integer', default = 1500, min = 250, max = 10000, step = 250, suffix = 'ms' },
        { path = 'sources.freefall.cooldown', section = 'Freefall', label = 'Cooldown', type = 'integer', default = 5000, min = 1000, max = 60000, step = 500, suffix = 'ms' },

        { path = 'effects.enabled', section = 'Effects', label = 'Effects enabled', type = 'boolean', default = true },
        { path = 'effects.blur', section = 'Effects', label = 'Screen blur', type = 'boolean', default = true },
        { path = 'effects.cameraShake', section = 'Effects', label = 'Camera shake', type = 'boolean', default = true },
        { path = 'effects.timecycle', section = 'Effects', label = 'Timecycle effect', type = 'boolean', default = false },
        { path = 'effects.ragdoll', section = 'Effects', label = 'Extreme-stress ragdoll', type = 'boolean', default = false },
        { path = 'effects.forcedSteering', section = 'Effects', label = 'Extreme-stress steering disturbance', type = 'boolean', default = false },
        { path = 'effects.mediumThreshold', section = 'Effects', label = 'Medium threshold', type = 'number', default = 50, min = 1, max = 100, step = 1, suffix = '%' },
        { path = 'effects.highThreshold', section = 'Effects', label = 'High threshold', type = 'number', default = 75, min = 1, max = 100, step = 1, suffix = '%' },
        { path = 'effects.extremeThreshold', section = 'Effects', label = 'Extreme threshold', type = 'number', default = 90, min = 1, max = 100, step = 1, suffix = '%' },
        { path = 'effects.minimumInterval', section = 'Effects', label = 'Minimum effect interval', type = 'integer', default = 15000, min = 5000, max = 120000, step = 1000, suffix = 'ms' },
        { path = 'effects.maximumInterval', section = 'Effects', label = 'Maximum effect interval', type = 'integer', default = 60000, min = 5000, max = 180000, step = 1000, suffix = 'ms' }
    }
}
