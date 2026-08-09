# dex_smallresources — Status + Needs + Stress + World Control v1.6.0

A compact ESX Legacy smallresources build with independent database-backed modules:

1. **Status & Needs** — an `esx_status` replacement with Dex-owned hunger/thirst defaults, configurable decay, and zero-needs damage.
2. **Stress System** — a configurable stress module using the internal ESX Status compatibility core, independent from the Status & Needs gameplay toggle.
3. **World Control** — nine isolated modules for Density, HUD Components, Disable Controls, Reticle, Disable Services, Disable Ambiance, Wanted Level Control, Disabled GTA Pickups, and NPC Weapon Drops.

All modules are configured from one in-game admin UI. Module state and tuning are persisted to MySQL, validated server-side, revisioned, audited, cached in Lua memory, and live-applied without database queries in gameplay hot paths.

## Design goals

- Preserve the standard `esx_status` API used by `esx_basicneeds`, `esx_optionalneeds`, and ESX-compatible HUDs.
- Keep one explicit owner for hunger/thirst depletion: Dex Status owns decay while external food/drink resources keep using the normal `esx_status:add` API.
- Store player hunger/thirst/stress values in the canonical ESX `users.status` column.
- Store module configuration separately in `dex_smallresources_modules`.
- Keep an administrator change history in `dex_smallresources_audit`.
- World Control contains only the nine requested compact world features; Combat, AFK, Vehicle Keys, Entities, Editor, Giftbox, Appearance Kit, and other legacy modules remain excluded.
- Uses `ox_lib` only where it removes real polling (client weapon cache / `lib.onCache`). No `ox_inventory` or `ox_target` dependency.

## Requirements

- `ox_lib`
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
ensure ox_lib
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

The UI is schema-driven, so new module fields automatically appear without duplicating configuration definitions in JavaScript. It supports:

- Status enable/disable
- Stress enable/disable
- Independent World Density/HUD/Controls/Reticle/Services/Ambiance/Wanted/Pickups/NPC Weapon Drops enable/disable
- Hunger/thirst defaults and decay
- Starvation/dehydration damage ownership and tuning
- Runtime Status settings
- Stress source tuning
- Stress effect tuning
- Job modifiers
- Weapon ignore list
- Reset-to-default form values
- MySQL save/update
- Revision conflict protection
- Audit history
- Module tabs for Status Needs/Damage/Runtime and Stress Sources/Effects/Integration
- Section quick-navigation inside each configuration page
- Unsaved-change detection
- Module architecture notes explaining compatibility boundaries

### Independent module state

`Status & Needs` and `Stress System` are independent gameplay switches. The internal `esx_status` compatibility/persistence core stays active as shared infrastructure so third-party status consumers and Stress do not disappear when Hunger/Thirst gameplay is disabled.

Examples:

- Status & Needs OFF + Stress ON → Hunger 0%, Thirst 0%, Stress continues normally.
- Status & Needs ON + Stress OFF → Hunger/Thirst continue normally, Stress is 0%.
- Both OFF → Hunger/Thirst/Stress present as 0%, while preserved player values remain stored for later re-enable.


## Compact World Control

World Control is intentionally not a port of the legacy monolithic `modules/world/client.lua`. The legacy resource is used only as a behavior/native reference. This compact build exposes nine independent database modules:

- `world_density` — ped, scenario-ped, vehicle, random-vehicle and parked-vehicle density multipliers. Disabled by default to preserve natural GTA density until explicitly enabled.
- `world_hud` — default GTA HUD component suppression and ammo HUD suppression. Component 14 is reserved for Reticle.
- `world_controls` — configurable GTA control IDs plus optional pistol-whip blocking.
- `world_reticle` — dedicated ownership of HUD component 14.
- `world_services` — dispatch service IDs 1-15. Default matrix keeps only PoliceRoadBlock (8) enabled.
- `world_ambiance` — ambient audio, police scanner, garbage trucks, random cops, distant sirens, far-draw vehicles, idle cameras, scenario types and scenario groups.
- `world_wanted` — independent max wanted-level ownership, optional clear-on-enable, and a slow enforcement watchdog. Disabled by default for backward-compatible upgrades.
- `world_pickups` — zero-loop, set-diff suppression for configured GTA pickup names. Disabled by default.
- `world_npc_weapon_drops` — bounded round-robin `CPed` processing with touched-ped/model tracking and clean restore. Disabled by default.

Density, HUD, Controls and Reticle share one packed World frame scheduler. Controls and Reticle use `ox_lib` weapon cache changes to avoid per-frame weapon/ped polling and can unregister their frame callbacks when no work is required. Services, Ambiance and Pickups are event-driven/static. Wanted uses only an optional slow watchdog, while NPC Weapon Drops uses one bounded interval worker; neither joins the per-frame scheduler. Config revisions call each component's `Update()` path instead of needless Stop/Start cycles. Disabling a module restores only the state that module owns.



### v1.6 World Control expansion

- Added `world_wanted`, `world_pickups`, and `world_npc_weapon_drops` as independent database-backed modules.
- All three are disabled by default so upgrading from v1.5 does not silently change existing gameplay.
- Wanted Level Control does not own dispatch services and adds no per-frame work.
- Disabled GTA Pickups hashes configured pickup names only on Start/Update and reconciles set differences without a loop.
- NPC Weapon Drops advances a round-robin cursor through bounded `CPed` slices, avoids repeated native calls for the same ped/model, prunes stale handles, and restores only matching NPCs Dex touched.
- Existing database bootstrap automatically seeds the three new module rows; no SQL migration is required.

### v1.5 optimization layer

- World modules stay as nine independent MySQL-backed modules, but the admin sidebar groups them under one collapsible **World Control** parent.
- Sidebar ordering/grouping comes from schema `ui` metadata instead of hard-coded JavaScript priorities.
- Clicking the World Control parent opens an aggregate overview; it is UI-only and is not a seventh backend module.
- Density uses slider + exact-number controls. HUD/control/scenario arrays use tag editors. Dispatch services render as a compact two-column switch matrix.
- The World frame scheduler iterates a packed callback array instead of `pairs()` over a hash table every frame.
- World module edits use `Start / Update / Stop`; normal config revisions no longer restart an already-active component.
- Controls and Reticle react to `lib.onCache('weapon', ...)` and only register frame work when needed.
- Dispatch updates apply only changed service IDs. Ambiance updates reconcile only changed booleans and scenario set differences.
- Runtime config edits broadcast `dex_smallresources:runtime:patch` for changed modules; full runtime snapshots are reserved for bootstrap/reconnect/admin snapshots.

Default dispatch matrix:

```text
1  PoliceAutomobile                    OFF
2  PoliceHelicopter                    OFF
3  FireDepartment                     OFF
4  SwatAutomobile                     OFF
5  AmbulanceDepartment                OFF
6  PoliceRiders                       OFF
7  PoliceVehicleRequest               OFF
8  PoliceRoadBlock                     ON
9  PoliceAutomobileWaitPulledOver      OFF
10 PoliceAutomobileWaitCruising        OFF
11 Gangs                               OFF
12 SwatHelicopter                      OFF
13 PoliceBoat                          OFF
14 ArmyVehicle                         OFF
15 BikerBackup                         OFF
```

## NUI lifecycle safety

The admin NUI is closed and fully transparent by default. The browser performs a readiness handshake with the client before Lua can give it focus. Closing the UI is idempotent and always releases NUI focus, including after resource restarts/stops. If a browser-side render fails, the UI fails closed instead of leaving a fullscreen overlay.

## Status & Needs compatibility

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

### Hunger / thirst ownership

Dex pre-registers `hunger` and `thirst` before firing `esx_status:loaded`. If `esx_basicneeds` registers the same names, Dex updates display metadata but intentionally ignores the duplicate BasicNeeds tick callback. This prevents BasicNeeds depletion and Dex depletion from running at the same time. Food/drink still works because BasicNeeds uses the normal `esx_status:add` event.

The Status UI configures:

- default hunger/thirst percentages used when no saved entry exists
- one shared decay interval
- independent hunger/thirst decay percentages
- zero-needs damage interval
- starvation and dehydration damage amounts
- stacked vs highest-only damage
- damage owner: `auto`, `dex`, or `external`

`auto` is the safe default. When the official `esx_basicneeds` resource is running, Dex suppresses its own damage loop so the BasicNeeds `esx_status:onTick` damage handler does not stack with Dex damage. When `dex` is selected and official `esx_basicneeds` is running, Dex suppresses its exact-zero `onTick` damage check while keeping the real status value at zero and the HUD mirror at 0%.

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
- Nearby explosions

Default visual effects are conservative and fully database-configurable:

- Screen blur: ON, configurable min/max pulse duration
- Camera shake: ON, configurable type and amplitude range
- Timecycle shader: OFF, configurable modifier name and strength range
- Motion blur: OFF
- Stumble/ragdoll: OFF, configurable threshold/duration/delay
- Forced steering: OFF, configurable chance/duration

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
modules/status/*                   ESX Status + hunger/thirst needs engine
modules/stress/*                   Stress sources/effects/APIs
modules/world/schema.lua            nine World Control database schemas
modules/world/frame.lua             shared frame scheduler
modules/world/components/*          isolated World native handlers
modules/world/client.lua            World runtime binding + cleanup
web/*                              dependency-free admin NUI
sql/001_initial.sql                optional manual DB provisioning
```

## Validation performed for this build

- `web/app.js` passed `node --check`.
- Schema paths are checked for duplicates across Status, Stress and the nine World Control schemas.
- Static compatibility checks confirmed the normal ESX Status event surface remains present.
- Dex-owned hunger/thirst decay is isolated in `modules/status/needs.lua`; built-in status tick callbacks remain no-op to prevent duplicate depletion.
- Zero-needs damage uses explicit ownership (`auto`/`dex`/`external`) to avoid double damage by default.
- NUI fail-closed defaults from the black-screen fix remain present.
- A live FiveM test is still required for your exact ESX BasicNeeds, HUD, artifact and MySQL environment.

## Non-compact reference audit

See `NON_COMPACT_STATUS_STRESS_AUDIT.md` for the exact Status/Stress/UI behaviors adopted from the uploaded legacy build and the behaviors intentionally rejected to preserve native ESX compatibility.
