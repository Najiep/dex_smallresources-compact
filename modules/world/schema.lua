DexSchemas = DexSchemas or {}

local WORLD_GROUP = 'world'
local WORLD_GROUP_LABEL = 'World Control'

local function worldUi(shortLabel, order, extra)
    local ui = {
        group = WORLD_GROUP,
        groupLabel = WORLD_GROUP_LABEL,
        shortLabel = shortLabel,
        groupOrder = 10,
        order = order
    }
    for key, value in pairs(extra or {}) do ui[key] = value end
    return ui
end

DexSchemas.world_density = {
    key = 'world_density',
    label = 'World · Density',
    description = 'Independent per-frame GTA population and traffic density control.',
    defaultEnabled = false,
    dependencies = {},
    ui = worldUi('Density', 0),
    tabs = {
        { key = 'density', label = 'Density', sections = { 'Population Density' } }
    },
    notes = {
        {
            title = 'Independent module',
            text = 'Disabling Density only stops Dex density multipliers. HUD, controls, reticle, dispatch services and ambiance continue independently.'
        },
        {
            title = 'One scheduler',
            text = 'Density registers into the shared World frame scheduler only while enabled. Config edits update cached primitive values without restarting the frame handler.'
        }
    },
    fields = {
        { path = 'peds', section = 'Population Density', label = 'Ped density', type = 'number', default = 1.0, min = 0.0, max = 2.0, step = 0.05, uiControl = 'range' },
        { path = 'scenarioPeds', section = 'Population Density', label = 'Scenario ped density', type = 'number', default = 1.0, min = 0.0, max = 2.0, step = 0.05, uiControl = 'range' },
        { path = 'vehicles', section = 'Population Density', label = 'Vehicle density', type = 'number', default = 1.0, min = 0.0, max = 2.0, step = 0.05, uiControl = 'range' },
        { path = 'randomVehicles', section = 'Population Density', label = 'Random vehicle density', type = 'number', default = 1.0, min = 0.0, max = 2.0, step = 0.05, uiControl = 'range' },
        { path = 'parkedVehicles', section = 'Population Density', label = 'Parked vehicle density', type = 'number', default = 1.0, min = 0.0, max = 2.0, step = 0.05, uiControl = 'range' }
    }
}

DexSchemas.world_hud = {
    key = 'world_hud',
    label = 'World · HUD Components',
    description = 'Hide selected GTA HUD components without owning the aiming reticle.',
    defaultEnabled = true,
    dependencies = {},
    ui = worldUi('HUD Components', 1),
    tabs = {
        { key = 'hud', label = 'HUD', sections = { 'HUD Components' } }
    },
    notes = {
        {
            title = 'Reticle is separate',
            text = 'HUD component 14 is reserved for the Reticle module so HUD and Reticle never fight over the same frame state.'
        }
    },
    fields = {
        {
            path = 'hideAmmo', section = 'HUD Components', label = 'Hide ammo HUD', type = 'boolean', default = true,
            description = 'Hide the default GTA ammo display each frame while this module is enabled.'
        },
        {
            path = 'components', section = 'HUD Components', label = 'Hidden component IDs', type = 'json', uiControl = 'tags',
            default = { 1, 2, 3, 4, 6, 7, 8, 9, 13, 17, 20 }, validator = 'hudComponents',
            description = 'GTA HUD component IDs. Component 14 is owned by the Reticle module.'
        }
    }
}

DexSchemas.world_controls = {
    key = 'world_controls',
    label = 'World · Disable Controls',
    description = 'Independent input suppression with event-driven pistol-whip state from ox_lib weapon cache.',
    defaultEnabled = true,
    dependencies = {},
    ui = worldUi('Disable Controls', 2),
    tabs = {
        { key = 'controls', label = 'Controls', sections = { 'Disabled Controls' } }
    },
    notes = {
        {
            title = 'No weapon polling',
            text = 'Pistol-whip state follows ox_lib cache.weapon changes. The frame hot path only applies controls that actually need suppression.'
        }
    },
    fields = {
        {
            path = 'disabled', section = 'Disabled Controls', label = 'Disabled control IDs', type = 'json', uiControl = 'tags', default = {}, validator = 'controlIds',
            description = 'GTA control IDs to disable while this module is enabled.'
        },
        {
            path = 'disablePistolWhip', section = 'Disabled Controls', label = 'Block pistol whip', type = 'boolean', default = true,
            description = 'Disable armed melee attack controls 140, 141 and 142 only while a weapon is equipped.'
        }
    }
}

DexSchemas.world_reticle = {
    key = 'world_reticle',
    label = 'World · Reticle',
    description = 'Own the default GTA aiming reticle separately from general HUD suppression.',
    defaultEnabled = true,
    dependencies = {},
    ui = worldUi('Reticle', 3),
    tabs = {
        { key = 'reticle', label = 'Reticle', sections = { 'Default Reticle' } }
    },
    notes = {
        {
            title = 'Weapon-aware',
            text = 'Reticle suppression registers into the frame scheduler only while a weapon is equipped and Hide Default Reticle is enabled.'
        }
    },
    fields = {
        {
            path = 'hideDefault', section = 'Default Reticle', label = 'Hide default reticle', type = 'boolean', default = true,
            description = 'Hide GTA HUD component 14 while an equipped weapon can show the default reticle.'
        }
    }
}

DexSchemas.world_services = {
    key = 'world_services',
    label = 'World · Disable Services',
    description = 'Control GTA dispatch services 1 through 15 with an explicit independent service matrix.',
    defaultEnabled = true,
    dependencies = {},
    ui = worldUi('Disable Services', 4, { compactSections = { 'Dispatch Services' } }),
    tabs = {
        { key = 'dispatch', label = 'Dispatch', sections = { 'Dispatch Services' } }
    },
    notes = {
        {
            title = 'Diff-based updates',
            text = 'Initial start applies all 15 services. Later edits call EnableDispatchService only for IDs whose state changed.'
        },
        {
            title = 'Clean restore',
            text = 'When this module is disabled or the resource stops, Dex re-enables all dispatch services it owns.'
        }
    },
    fields = {
        { path = 'dispatch.policeAutomobile', section = 'Dispatch Services', label = '[1] PoliceAutomobile', type = 'boolean', default = false },
        { path = 'dispatch.policeHelicopter', section = 'Dispatch Services', label = '[2] PoliceHelicopter', type = 'boolean', default = false },
        { path = 'dispatch.fireDepartment', section = 'Dispatch Services', label = '[3] FireDepartment', type = 'boolean', default = false },
        { path = 'dispatch.swatAutomobile', section = 'Dispatch Services', label = '[4] SwatAutomobile', type = 'boolean', default = false },
        { path = 'dispatch.ambulanceDepartment', section = 'Dispatch Services', label = '[5] AmbulanceDepartment', type = 'boolean', default = false },
        { path = 'dispatch.policeRiders', section = 'Dispatch Services', label = '[6] PoliceRiders', type = 'boolean', default = false },
        { path = 'dispatch.policeVehicleRequest', section = 'Dispatch Services', label = '[7] PoliceVehicleRequest', type = 'boolean', default = false },
        { path = 'dispatch.policeRoadBlock', section = 'Dispatch Services', label = '[8] PoliceRoadBlock', type = 'boolean', default = true },
        { path = 'dispatch.policeAutomobileWaitPulledOver', section = 'Dispatch Services', label = '[9] PoliceAutomobileWaitPulledOver', type = 'boolean', default = false },
        { path = 'dispatch.policeAutomobileWaitCruising', section = 'Dispatch Services', label = '[10] PoliceAutomobileWaitCruising', type = 'boolean', default = false },
        { path = 'dispatch.gangs', section = 'Dispatch Services', label = '[11] Gangs', type = 'boolean', default = false },
        { path = 'dispatch.swatHelicopter', section = 'Dispatch Services', label = '[12] SwatHelicopter', type = 'boolean', default = false },
        { path = 'dispatch.policeBoat', section = 'Dispatch Services', label = '[13] PoliceBoat', type = 'boolean', default = false },
        { path = 'dispatch.armyVehicle', section = 'Dispatch Services', label = '[14] ArmyVehicle', type = 'boolean', default = false },
        { path = 'dispatch.bikerBackup', section = 'Dispatch Services', label = '[15] BikerBackup', type = 'boolean', default = false }
    }
}

DexSchemas.world_ambiance = {
    key = 'world_ambiance',
    label = 'World · Disable Ambiance',
    description = 'Independent ambient-world suppression with diff-based persistent-native and scenario reconciliation.',
    defaultEnabled = true,
    dependencies = {},
    ui = worldUi('Disable Ambiance', 5),
    tabs = {
        { key = 'ambient', label = 'Ambiance', sections = { 'Ambient World', 'Scenarios' } }
    },
    notes = {
        {
            title = 'Positive state settings',
            text = 'Each switch describes the GTA feature state directly: OFF means Dex suppresses that ambient feature while this module is enabled.'
        },
        {
            title = 'Set-diff scenarios',
            text = 'Scenario updates only restore removed names and disable newly-added names. Unchanged scenario entries are never touched again.'
        }
    },
    fields = {
        { path = 'ambientAudio', section = 'Ambient World', label = 'Ambient audio', type = 'boolean', default = false },
        { path = 'policeScanner', section = 'Ambient World', label = 'Police scanner', type = 'boolean', default = false },
        { path = 'garbageTrucks', section = 'Ambient World', label = 'Garbage trucks', type = 'boolean', default = false },
        { path = 'randomCops', section = 'Ambient World', label = 'Random cops', type = 'boolean', default = false },
        { path = 'distantSirens', section = 'Ambient World', label = 'Distant cop sirens', type = 'boolean', default = false },
        { path = 'farDrawVehicles', section = 'Ambient World', label = 'Far-draw vehicles', type = 'boolean', default = false },
        { path = 'idleCamera', section = 'Ambient World', label = 'Idle cameras', type = 'boolean', default = false },
        {
            path = 'disabledScenarioTypes', section = 'Scenarios', label = 'Disabled scenario types', type = 'json', uiControl = 'tags', default = {}, validator = 'scenarioNames',
            description = 'GTA scenario type names to disable while this module is active.'
        },
        {
            path = 'disabledScenarioGroups', section = 'Scenarios', label = 'Disabled scenario groups', type = 'json', uiControl = 'tags', default = {}, validator = 'scenarioNames',
            description = 'GTA scenario group names to disable while this module is active.'
        }
    }
}

DexSchemas.world_wanted = {
    key = 'world_wanted',
    label = 'World · Wanted Level Control',
    description = 'Own GTA wanted-level limits independently from dispatch-service configuration.',
    defaultEnabled = false,
    dependencies = {},
    ui = worldUi('Wanted Level', 6),
    tabs = {
        { key = 'wanted', label = 'Wanted', sections = { 'Wanted Level' } }
    },
    notes = {
        {
            title = 'Independent ownership',
            text = 'This module only owns wanted-level natives. Dispatch services remain exclusively owned by Disable Services.'
        },
        {
            title = 'Slow watchdog',
            text = 'The configured max level is applied immediately. Optional enforcement uses a slow interval and never joins the per-frame World scheduler.'
        }
    },
    fields = {
        {
            path = 'maxWantedLevel', section = 'Wanted Level', label = 'Maximum wanted level', type = 'integer', default = 0, min = 0, max = 5,
            description = 'Maximum GTA wanted level while this module is enabled. Zero disables normal wanted escalation.'
        },
        {
            path = 'clearWantedOnEnable', section = 'Wanted Level', label = 'Clear current wanted level on enable', type = 'boolean', default = true,
            description = 'Immediately clear the local player wanted level when the module transitions from disabled to enabled.'
        },
        {
            path = 'enforceLimit', section = 'Wanted Level', label = 'Enforce wanted limit', type = 'boolean', default = true,
            description = 'Periodically re-assert the cap and clamp a current wanted level above the configured maximum.'
        },
        {
            path = 'enforcementInterval', section = 'Wanted Level', label = 'Enforcement interval', type = 'integer', default = 2500, min = 500, max = 30000, step = 250, suffix = 'ms',
            description = 'Slow watchdog interval. This is not a per-frame loop.'
        }
    }
}

DexSchemas.world_pickups = {
    key = 'world_pickups',
    label = 'World · Disabled GTA Pickups',
    description = 'Disable selected GTA pickup types for the local player with zero permanent polling loops.',
    defaultEnabled = false,
    dependencies = {},
    ui = worldUi('GTA Pickups', 7),
    tabs = {
        { key = 'pickups', label = 'Pickups', sections = { 'Disabled Pickups' } }
    },
    notes = {
        {
            title = 'Zero-loop implementation',
            text = 'Pickup names are hashed once during Start/Update. Live edits use set-diff reconciliation so unchanged pickup types receive no extra native calls.'
        },
        {
            title = 'Clean restore',
            text = 'Removed entries, module disable and resource stop re-enable only pickup hashes previously disabled by Dex.'
        }
    },
    fields = {
        {
            path = 'disabledPickups', section = 'Disabled Pickups', label = 'Disabled pickup types', type = 'json', uiControl = 'tags', default = {}, validator = 'pickupNames',
            description = 'GTA pickup type names such as PICKUP_WEAPON_PISTOL or PICKUP_ARMOUR_STANDARD.'
        }
    }
}

DexSchemas.world_npc_weapon_drops = {
    key = 'world_npc_weapon_drops',
    label = 'World · NPC Weapon Drops',
    description = 'Control ambient NPC weapon drops with a bounded round-robin CPed scanner instead of a frame loop.',
    defaultEnabled = false,
    dependencies = {},
    ui = worldUi('NPC Weapon Drops', 8),
    tabs = {
        { key = 'drops', label = 'Weapon Drops', sections = { 'NPC Weapon Drops', 'Scanner' } }
    },
    notes = {
        {
            title = 'Bounded round-robin scan',
            text = 'Each pass inspects only a configured slice of CPed and advances its cursor, avoiding repeated work on only the first entities in the pool.'
        },
        {
            title = 'Touched-ped tracking',
            text = 'Dex applies the native once per observed ped/model and periodically prunes stale handles. Disable/restore only touches matching NPC entities Dex previously changed.'
        }
    },
    fields = {
        {
            path = 'allowDrops', section = 'NPC Weapon Drops', label = 'Allow NPC weapon drops', type = 'boolean', default = false,
            description = 'OFF suppresses weapon drops from non-player peds while this module is enabled. ON restores Dex-touched NPCs and stops the scanner.'
        },
        {
            path = 'scanInterval', section = 'Scanner', label = 'Scan interval', type = 'integer', default = 4000, min = 1000, max = 30000, step = 500, suffix = 'ms',
            description = 'Delay between bounded CPed scan passes.'
        },
        {
            path = 'maxPedsPerPass', section = 'Scanner', label = 'Maximum peds per pass', type = 'integer', default = 128, min = 16, max = 512, step = 16,
            description = 'Maximum CPed pool entries inspected per scan pass to cap client work.'
        }
    }
}

