# dex_smallresources — Compact Status + Stress

A clean ESX Legacy rebuild focused on two independently managed modules:

1. **Status Core** — a native-compatible replacement for `esx_status`.
2. **Stress System** — a configurable stress module backed by Status Core.

Both modules are configured from one in-game admin UI. Module state and tuning are persisted to MySQL, validated server-side, revisioned, audited, cached in Lua memory, and live-applied without database queries in gameplay hot paths.

## Design goals

- Preserve the standard `esx_status` API used by `esx_basicneeds`, `esx_optionalneeds`, and ESX-compatible HUDs.
- Keep hunger/thirst ownership in `esx_basicneeds` instead of duplicating depletion logic.
- Store player hunger/thirst/stress values in the canonical ESX `users.status` column.
- Store module configuration separately in `dex_smallresources_modules`.
- Keep an administrator change history in `dex_smallresources_audit`.
- No World, Combat, AFK, Vehicle Keys, Entities, Editor, Giftbox, Appearance Kit, or other legacy modules.
- No `ox_lib`, `ox_inventory`, or `ox_target` dependency.

## Requirements

- `es_extended`
- `oxmysql`
- A normal ESX `users` table

The resource declares `provide 'esx_status'`, so do **not** run a second standalone `esx_status` resource at the same time.

## Install

1. Keep the folder name as `dex_smallresources`.
2. Remove/disable the standalone `esx_status` resource if present.
3. Ensure `oxmysql` and `es_extended` start first.
4. Start `dex_smallresources` before resources such as `esx_basicneeds` when possible.
5. Add the admin ACE permission.

Example `server.cfg`:

```cfg
ensure oxmysql
ensure es_extended
ensure dex_smallresources
ensure esx_basicneeds

add_ace group.admin dex.smallresources.admin allow
```

The resource automatically creates:

- `dex_smallresources_modules`
- `dex_smallresources_audit`
- `users.status` if the ESX users table exists and the column is missing

`sql/001_initial.sql` is also included for manual database provisioning.

## Admin UI

Open the database-backed control panel with:

```text
/dexmodules
```

The command is authorized server-side using:

```text
dex.smallresources.admin
```

The UI supports:

- Status enable/disable
- Stress enable/disable
- Runtime Status settings
- Stress source tuning
- Stress effect tuning
- Job modifiers
- Weapon ignore list
- Reset-to-default form values
- MySQL save/update
- Revision conflict protection
- Audit history

### Desired vs effective module state

Stress depends on Status.

If Status is disabled while Stress remains configured as enabled:

- Status desired: OFF / effective: OFF
- Stress desired: ON / effective: OFF (suspended by dependency)

When Status is enabled again, Stress automatically resumes without changing its saved database preference.

## NUI lifecycle safety

The admin NUI is closed and fully transparent by default. The browser performs a readiness handshake with the client before Lua can give it focus. Closing the UI is idempotent and always releases NUI focus, including after resource restarts/stops. If a browser-side render fails, the UI fails closed instead of leaving a fullscreen overlay.

## Status Core compatibility

The rebuild keeps the standard event surface:

```lua
TriggerEvent('esx_status:registerStatus', name, default, color, visible, tickCallback)
TriggerEvent('esx_status:unregisterStatus', name)

TriggerEvent('esx_status:set', name, value)
TriggerEvent('esx_status:add', name, value)
TriggerEvent('esx_status:remove', name, value)

TriggerEvent('esx_status:getStatus', name, function(status)
    print(status.val, status.getPercent())
end)

TriggerEvent('esx_status:getAllStatus', function(statuses)
    print(#statuses)
end)

AddEventHandler('esx_status:loaded', function()
end)

AddEventHandler('esx_status:onTick', function(statuses)
end)
```

`Config.StatusMax` is intentionally fixed at `1,000,000` for ESX compatibility and is not editable from the UI.

The resource intentionally ships no gameplay HUD. ESX-compatible HUDs should consume the normal status events/data.

## Stress model

Stress is registered as a normal `esx_status` entry:

- raw: `0 .. 1,000,000`
- percent: `0 .. 100`
- default: `0`

The database UI can configure these sources independently:

- Shooting
- Speeding
- Vehicle crashes
- Player damage
- Melee combat
- Low health
- Freefall

Default visual effects are conservative:

- Screen blur: ON
- Camera shake: ON
- Timecycle: OFF
- Ragdoll: OFF
- Forced steering: OFF

Effects are always cleaned up when Stress is disabled or the resource stops.

## Stress compatibility mirror

When enabled in the Stress configuration, the local player state bag mirrors Stress as an integer percentage:

```lua
local stress = LocalPlayer.state.stress or 0
```

`esx_status` remains the source of truth; the state bag is only a compatibility mirror.

## Client exports

```lua
local stress = exports.dex_smallresources:GetStress()
exports.dex_smallresources:AddStress(5)
exports.dex_smallresources:RemoveStress(5)
exports.dex_smallresources:SetStress(50)
exports.dex_smallresources:ResetStress()
```

Client export amounts use the `0..100` percentage scale.

## Server exports

```lua
local stress = exports.dex_smallresources:GetPlayerStress(source)
exports.dex_smallresources:AddPlayerStress(source, 5)
exports.dex_smallresources:RemovePlayerStress(source, 5)
exports.dex_smallresources:SetPlayerStress(source, 50)
exports.dex_smallresources:ResetPlayerStress(source)
```

Migration-friendly aliases are also provided server-side:

```lua
exports.dex_smallresources:getStress(source)
exports.dex_smallresources:gainStress(source, amount)
exports.dex_smallresources:relieveStress(source, amount)
```

Prefer server exports for trusted gameplay integrations such as items, medical systems, drugs, yoga, beds, or jobs.

## Database architecture

### Player data

`users.status`

Contains the normal ESX status array, for example:

```json
[
  { "name": "hunger", "val": 800000, "percent": 80 },
  { "name": "thirst", "val": 600000, "percent": 60 },
  { "name": "stress", "val": 250000, "percent": 25 }
]
```

### Module configuration

`dex_smallresources_modules`

Stores:

- module key
- desired enabled state
- JSON configuration
- revision
- last administrator
- timestamps

### Audit history

`dex_smallresources_audit`

Stores old/new module state and configuration for every successful UI save.

## Performance model

MySQL is only used for persistence and administrator configuration operations.

Gameplay reads configuration from an in-memory cache. UI saves update MySQL first, then update the cache and broadcast the new runtime snapshot. Module loops use generation tokens so config edits or enable/disable operations do not accumulate duplicate threads.

## Files

```text
config/bootstrap.lua               infrastructure-only settings
core/client/runtime.lua            client module-state cache
core/client/admin.lua              NUI bridge
core/server/config_repository.lua  DB/schema validation + revisions + audit
core/server/module_manager.lua     desired/effective dependency state
core/server/admin.lua              ACE-protected UI callbacks
modules/status/*                   ESX Status compatibility engine
modules/stress/*                   Stress sources/effects/APIs
web/*                              dependency-free admin NUI
sql/001_initial.sql                optional manual DB provisioning
```

## Validation performed for this build

- NUI JavaScript passed `node --check`.
- The patched NUI script passed a top-level runtime smoke test with a stubbed browser environment.
- The patched `core/client/admin.lua` parsed successfully with Lua.
- The patch was diff-checked so only the NUI lifecycle files, README, and resource version changed; Status/Stress/database gameplay logic was left untouched.

A live FiveM client test is still required to verify CEF transparency/focus behavior on your exact artifact build and to verify your ESX/HUD/database integration together.
