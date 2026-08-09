DexSchemas = DexSchemas or {}

DexSchemas.stress = {
    key = 'stress',
    label = 'Stress System',
    description = 'ESX-status-backed stress generation, effects and compatibility APIs.',
    defaultEnabled = true,
    dependencies = {},
    ui = { order = 1 },
    tabs = {
        { key = 'sources', label = 'Sources', sections = { 'Shooting', 'Speeding', 'Vehicle Crash', 'Explosion', 'Player Damage', 'Melee', 'Low Health', 'Freefall' } },
        { key = 'effects', label = 'Effects', sections = { 'Effect Thresholds', 'Screen Blur', 'Screen Shader', 'Camera Shake', 'Motion Blur', 'Stumble', 'Advanced Vehicle Effect' } },
        { key = 'integration', label = 'Integration', sections = { 'General' } }
    },
    notes = {
        {
            title = 'Independent runtime',
            text = 'Stress is independent from the Status & Needs toggle. The internal esx_status compatibility core stays available as shared infrastructure, while this module controls only stress generation/effects.'
        },
        {
            title = 'Live configuration',
            text = 'Saving from the UI updates MySQL, increments the revision, writes an audit entry, then restarts only the Stress runtime loops.'
        },
        {
            title = 'Safe defaults',
            text = 'Visual effects are conservative by default. Forced steering and stumble/ragdoll behavior remain optional.'
        }
    },
    fields = {
        { path = 'mirrorStateBag', section = 'General', label = 'Local state-bag mirror', type = 'boolean', default = true,
          description = 'Expose LocalPlayer.state.stress as a 0-100 HUD compatibility mirror.' },
        { path = 'jobModifiers', section = 'General', label = 'Job modifiers', type = 'json', default = { police = 0.5, ambulance = 0.75 },
          description = 'JSON object of ESX job names to stress multipliers from 0.0 to 2.0.', validator = 'jobModifiers' },

        { path = 'sources.shooting.enabled', section = 'Shooting', label = 'Enabled', type = 'boolean', default = true,
          description = 'Generate stress from non-ignored weapon fire.' },
        { path = 'sources.shooting.chance', section = 'Shooting', label = 'Chance per shot', type = 'number', default = 0.30, min = 0.0, max = 1.0, step = 0.05 },
        { path = 'sources.shooting.minGain', section = 'Shooting', label = 'Minimum stress gain', type = 'number', default = 1, min = 0, max = 25, step = 0.5, suffix = '%' },
        { path = 'sources.shooting.maxGain', section = 'Shooting', label = 'Maximum stress gain', type = 'number', default = 3, min = 0, max = 25, step = 0.5, suffix = '%' },
        { path = 'sources.shooting.cooldown', section = 'Shooting', label = 'Cooldown', type = 'integer', default = 750, min = 100, max = 10000, step = 50, suffix = 'ms' },
        { path = 'sources.shooting.ignoreSilenced', section = 'Shooting', label = 'Ignore silenced shots', type = 'boolean', default = true },
        { path = 'sources.shooting.ignoredWeapons', section = 'Shooting', label = 'Ignored weapons', type = 'json',
          default = { 'WEAPON_PETROLCAN', 'WEAPON_HAZARDCAN', 'WEAPON_FIREEXTINGUISHER' },
          description = 'JSON array of weapon names that should never generate shooting stress.', validator = 'stringArray' },

        { path = 'sources.speeding.enabled', section = 'Speeding', label = 'Enabled', type = 'boolean', default = true,
          description = 'Generate stress while the player is the driver above the configured threshold.' },
        { path = 'sources.speeding.unit', section = 'Speeding', label = 'Speed unit', type = 'enum', default = 'kmh', options = { 'kmh', 'mph' } },
        { path = 'sources.speeding.threshold', section = 'Speeding', label = 'Speed threshold', type = 'number', default = 130, min = 20, max = 400, step = 5 },
        { path = 'sources.speeding.seatbeltAware', section = 'Speeding', label = 'Seatbelt-aware threshold', type = 'boolean', default = true },
        { path = 'sources.speeding.seatbeltThreshold', section = 'Speeding', label = 'Buckled threshold', type = 'number', default = 160, min = 20, max = 400, step = 5 },
        { path = 'sources.speeding.minGain', section = 'Speeding', label = 'Minimum stress gain', type = 'number', default = 1, min = 0, max = 20, step = 0.5, suffix = '%' },
        { path = 'sources.speeding.maxGain', section = 'Speeding', label = 'Maximum stress gain', type = 'number', default = 2, min = 0, max = 20, step = 0.5, suffix = '%' },
        { path = 'sources.speeding.cooldown', section = 'Speeding', label = 'Cooldown', type = 'integer', default = 3000, min = 500, max = 30000, step = 250, suffix = 'ms' },

        { path = 'sources.crash.enabled', section = 'Vehicle Crash', label = 'Enabled', type = 'boolean', default = true,
          description = 'Use vehicle body-health loss to detect meaningful collisions.' },
        { path = 'sources.crash.minimumDamage', section = 'Vehicle Crash', label = 'Minimum body-health loss', type = 'number', default = 75, min = 1, max = 500, step = 5 },
        { path = 'sources.crash.multiplier', section = 'Vehicle Crash', label = 'Damage multiplier', type = 'number', default = 0.025, min = 0, max = 1, step = 0.005 },
        { path = 'sources.crash.maximumGain', section = 'Vehicle Crash', label = 'Maximum stress gain', type = 'number', default = 15, min = 0, max = 50, step = 1, suffix = '%' },
        { path = 'sources.crash.cooldown', section = 'Vehicle Crash', label = 'Cooldown', type = 'integer', default = 3000, min = 500, max = 30000, step = 250, suffix = 'ms' },

        { path = 'sources.explosion.enabled', section = 'Explosion', label = 'Enabled', type = 'boolean', default = true,
          description = 'Generate stress when an explosion is detected close to the player.' },
        { path = 'sources.explosion.radius', section = 'Explosion', label = 'Detection radius', type = 'number', default = 20, min = 2, max = 100, step = 1, suffix = 'm' },
        { path = 'sources.explosion.gain', section = 'Explosion', label = 'Stress gain', type = 'number', default = 8, min = 0, max = 50, step = 0.5, suffix = '%' },
        { path = 'sources.explosion.cooldown', section = 'Explosion', label = 'Cooldown', type = 'integer', default = 3000, min = 500, max = 30000, step = 250, suffix = 'ms' },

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

        { path = 'effects.enabled', section = 'Effect Thresholds', label = 'Effects enabled', type = 'boolean', default = true },
        { path = 'effects.mediumThreshold', section = 'Effect Thresholds', label = 'Medium threshold', type = 'number', default = 50, min = 1, max = 100, step = 1, suffix = '%' },
        { path = 'effects.highThreshold', section = 'Effect Thresholds', label = 'High threshold', type = 'number', default = 75, min = 1, max = 100, step = 1, suffix = '%' },
        { path = 'effects.extremeThreshold', section = 'Effect Thresholds', label = 'Extreme threshold', type = 'number', default = 90, min = 1, max = 100, step = 1, suffix = '%' },
        { path = 'effects.minimumInterval', section = 'Effect Thresholds', label = 'Minimum effect interval', type = 'integer', default = 15000, min = 5000, max = 120000, step = 1000, suffix = 'ms' },
        { path = 'effects.maximumInterval', section = 'Effect Thresholds', label = 'Maximum effect interval', type = 'integer', default = 60000, min = 5000, max = 180000, step = 1000, suffix = 'ms' },

        { path = 'effects.blur.enabled', section = 'Screen Blur', label = 'Enabled', type = 'boolean', default = true },
        { path = 'effects.blur.minDuration', section = 'Screen Blur', label = 'Minimum duration', type = 'integer', default = 600, min = 100, max = 10000, step = 100, suffix = 'ms' },
        { path = 'effects.blur.maxDuration', section = 'Screen Blur', label = 'Maximum duration', type = 'integer', default = 1400, min = 100, max = 15000, step = 100, suffix = 'ms' },

        { path = 'effects.timecycle.enabled', section = 'Screen Shader', label = 'Enabled', type = 'boolean', default = false },
        { path = 'effects.timecycle.name', section = 'Screen Shader', label = 'Timecycle modifier', type = 'text', default = 'REDMIST_blend',
          description = 'GTA V timecycle modifier name. Leave this at a known valid modifier.' },
        { path = 'effects.timecycle.minStrength', section = 'Screen Shader', label = 'Minimum strength', type = 'number', default = 0.10, min = 0.0, max = 1.0, step = 0.05 },
        { path = 'effects.timecycle.maxStrength', section = 'Screen Shader', label = 'Maximum strength', type = 'number', default = 0.45, min = 0.0, max = 1.0, step = 0.05 },

        { path = 'effects.shake.enabled', section = 'Camera Shake', label = 'Enabled', type = 'boolean', default = true },
        { path = 'effects.shake.type', section = 'Camera Shake', label = 'Shake type', type = 'text', default = 'DRUNK_SHAKE' },
        { path = 'effects.shake.minAmplitude', section = 'Camera Shake', label = 'Minimum amplitude', type = 'number', default = 0.05, min = 0.0, max = 2.0, step = 0.05 },
        { path = 'effects.shake.maxAmplitude', section = 'Camera Shake', label = 'Maximum amplitude', type = 'number', default = 0.30, min = 0.0, max = 2.0, step = 0.05 },

        { path = 'effects.motionBlur.enabled', section = 'Motion Blur', label = 'Enabled', type = 'boolean', default = false,
          description = 'Temporarily apply ped motion blur during a stress pulse.' },

        { path = 'effects.stumble.enabled', section = 'Stumble', label = 'Enabled', type = 'boolean', default = false,
          description = 'Optional high-stress stumble/ragdoll effect inspired by the legacy system.' },
        { path = 'effects.stumble.minStress', section = 'Stumble', label = 'Minimum stress', type = 'number', default = 90, min = 1, max = 100, step = 1, suffix = '%' },
        { path = 'effects.stumble.durationMin', section = 'Stumble', label = 'Minimum duration', type = 'integer', default = 900, min = 250, max = 10000, step = 100, suffix = 'ms' },
        { path = 'effects.stumble.durationMax', section = 'Stumble', label = 'Maximum duration', type = 'integer', default = 1800, min = 250, max = 15000, step = 100, suffix = 'ms' },
        { path = 'effects.stumble.minDelay', section = 'Stumble', label = 'Minimum delay', type = 'integer', default = 12000, min = 1000, max = 180000, step = 1000, suffix = 'ms' },
        { path = 'effects.stumble.maxDelay', section = 'Stumble', label = 'Maximum delay', type = 'integer', default = 26000, min = 1000, max = 240000, step = 1000, suffix = 'ms' },

        { path = 'effects.forcedSteering.enabled', section = 'Advanced Vehicle Effect', label = 'Forced steering enabled', type = 'boolean', default = false,
          description = 'Optional extreme-stress steering disturbance. Disabled by default because it directly changes vehicle control.' },
        { path = 'effects.forcedSteering.chance', section = 'Advanced Vehicle Effect', label = 'Trigger chance', type = 'number', default = 0.10, min = 0.0, max = 1.0, step = 0.05 },
        { path = 'effects.forcedSteering.duration', section = 'Advanced Vehicle Effect', label = 'Steering duration', type = 'integer', default = 180, min = 50, max = 2000, step = 25, suffix = 'ms' }
    }
}
