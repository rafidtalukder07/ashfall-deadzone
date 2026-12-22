# Ashfall: Deadzone v0.1 Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Build and ship **Ashfall: Deadzone v0.1**—a playable, offline-capable, 120fps native iOS open-world first-person zombie extraction shooter in Godot 4 with PlayStation DualSense/DualShock support, deep destruction/crafting/fortifications, and an automated 100% free GitHub Actions unsigned `.ipa` + `.pck` Release pipeline.

**Architecture:** Single-player Godot 4.7.2-stable project using the native iOS Metal (`mobile`) renderer, modular autoloads (`EventBus`, `GameState`, `SaveManager`, `PackManager`), a deterministic 16×16 streamed open world (1,600 m × 1,600 m) with 3 concentric Threat Zones, pooled zombie AI driven by a 3 m ground-plane flow-field for zero-hitch trap-tunnel pathing, and an unsigned `.ipa` CI workflow on free `macos-latest` runners publishing to GitHub Releases.

**Tech Stack:** Godot 4.7.2-stable (GDScript), Apple Metal (`mobile` renderer), Xcode (`xcodebuild CODE_SIGNING_ALLOWED=NO`), GitHub Actions (`macos-latest` + `ubuntu-latest`), GitHub Releases.

**Spec:** `/home/antigravity/docs/superpowers/specs/2026-12-22-deadzone-protocol-design.md`

## Global Constraints

- Engine: Godot 4.7.2-stable with native iOS Metal (`mobile`) rendering method.
- Target device & frame rate: iPhone 17 Pro (A19 Pro, 12 GB RAM, 120Hz ProMotion) — `CADisableMinimumFrameDurationOnPhone=true`, locked 120fps target, peak active RAM under 3.0 GB.
- Core unsigned `.ipa` size must stay under 150 MB; heavy future assets ship as `.pck` packs (up to 2 GiB each) on GitHub Releases.
- 100% free CI: public GitHub repo `rafidtalukder07/ashfall-deadzone`, Bundle ID `com.deadzone.ashfall`, standard `macos-latest` runner only (never billed larger/Pro runners).
- Offline-first: after optional `.pck` download into `user://packs/` (excluded from iCloud backup), the game runs 100% offline with zero required network calls.
- Controller-first: every menu, HUD prompt, radial wheel, and interaction must be 100% navigable with a PlayStation DualSense/DualShock controller, with auto-switching PlayStation/touch prompts and contextual in-game tips.

## Review Focus

- **Corrupted or missing save/manifest JSON on boot:** `SaveManager` and `PackManager` must fall back cleanly to valid defaults without crashing or wiping healthy fields if `profile.json`, `endless_world.json`, or `manifest.json` is truncated, offline, or missing keys.
- **Zero-weapon soft-lock after death in Extraction mode:** Dying or missing Exfil must clear unextracted backpack/contraband items while always preserving the 2 Insured Loadout Slots so the player can always deploy armed.
- **Chunk boundary coordinates & negative/out-of-bounds world positions:** `WorldConfig` and `FlowFieldGrid` must clamp or map boundary coordinates (`-800.0` to `+800.0`) cleanly without array out-of-bounds errors when players walk to map edges or place fortifications on chunk borders.
- **Controller disconnect/reconnect mid-combat or mid-menu:** `InputDeviceTracker` must cleanly toggle touch controls and button prompts without dropping focus or leaving stuck movement/fire inputs.
- **Blocked fortification wall-off deadlock:** When a player completely encloses themselves with fortifications, `FlowFieldGrid` must still produce a valid target wall segment for zombies to attack rather than causing infinite loops or frozen zombies.

---

## File Structure

- `project.godot` — Godot 4.7.2 config, Metal `mobile` renderer, 120fps physics/display, PlayStation InputMap, Autoloads.
- `export_presets.cfg` — iOS export preset (`com.deadzone.ashfall`, Landscape, Metal, `Info.plist` keys).
- `scripts/autoload/event_bus.gd` — Typed signal hub decoupling combat, building, economy, contracts, and UI.
- `scripts/autoload/game_state.gd` — Active run state (mode, Essence, materials, active zone, perks, timer, storm radius).
- `scripts/data/weapon_catalog.gd` — 12 realistic weapons + Arc-Rail Disruptor, 5 rarities, PaP I–III, 4 ammo mods.
- `scripts/data/zombie_catalog.gd` — 10 zombie variants + Zone III Abomination boss stats and zone spawn tables.
- `scripts/data/craft_catalog.gd` — 5 materials, 4 fortification pieces × 3 tiers, 6 traps, crafting recipes, 6 perks, 4 abilities.
- `scripts/systems/save_manager.gd` — Persistent `profile.json` + `endless_world.json` serialization, death/exfil commit, Material Bank crafting.
- `scripts/systems/pack_manager.gd` — Offline-safe GitHub Releases `manifest.json` parser, SHA-256 verifier, `.pck` downloader/mounter.
- `scripts/world/world_config.gd` — Deterministic 16×16 chunk layout, concentric Threat Zones I/II/III, 8 POIs, Escort road splines.
- `scripts/world/destructible_prop.gd` — Destructible props (cars, crates, barricades, crystals) with HP, hit flash, material drops.
- `scripts/world/chunk_generator.gd` — Deterministic chunk builder (batched building shells, destructible props, terminals, Exfil beacons).
- `scripts/world/chunk_streamer.gd` — 5×5 active chunk window, chunk-delta memory store, dynamic time-of-day & fog.
- `scripts/player/input_device_tracker.gd` — DualSense/DualShock vs. Touch detector and button-label formatter.
- `scripts/player/fps_controller.gd` — 120fps CharacterBody3D movement, slide/mantle, aim assist, deadzones, rumble, armor/HP.
- `scripts/player/weapon_controller.gd` — Ballistics, recoil, ADS, procedural 3D weapon viewmodels, reload, ammo mods, harvest swing.
- `scripts/building/build_grid_manager.gd` — 3 m × 3 m fortification placement, Wood/Stone/Metal upgrades/repairs, chunk-delta sync.
- `scripts/building/trap_actor.gd` — 6 tactical traps (Floor Spikes, Electric Ceiling, Wall Launcher, Sentry Turret, Cryo Pad, C4/Wire).
- `scripts/ai/flow_field_grid.gd` — Fast 3 m ground-plane cost/flow-field for trap-tunnel funneling and breach-target selection.
- `scripts/ai/zombie_actor.gd` — Pooled zombie controller for all 10 variants + Zone III Abomination boss.
- `scripts/ai/zombie_pool.gd` — Pre-allocated pool, distance-tiered AI tick rates, zone-scaled horde director.
- `scripts/systems/contract_manager.gd` — 6 contract state machines + Reward Rift spawning.
- `scripts/systems/ability_manager.gd` — 6 Perk Sodas + 4 Field Abilities.
- `scripts/systems/match_manager.gd` — 45-min Extraction Run + Storm + Exfil Chopper sequence + Endless Free-Roam.
- `scripts/ui/tips_manager.gd` — Contextual control prompts, first-encounter tip triggers, 25+ loading tips, Survival Guide data.
- `scripts/ui/hud_controller.gd` — Tactical HUD, minimap, Build Mode bar, Crafting Radial, touch fallback overlay.
- `scripts/ui/menu_controller.gd` — Controller-navigable Main Menu, Loadout/Stash/Crafting, Tactical Map, Pause, Settings, Guide.
- `scenes/main.tscn` & `scripts/main.gd` — Root scene wiring Pack Manager, Menus, Loading Screen, and World.
- `tests/run_tests.gd` & `tests/test_*.gd` — Headless GDScript test suite runnable in CI (`godot --headless --script tests/run_tests.gd`).
- `.github/workflows/build-ios.yml` — Linux test job + free `macos-latest` unsigned `.ipa` build & GitHub Release publisher.

---

### Task 1: Project Scaffold, Headless Test Runner & Core Autoloads

**Files:**
- Create: `/home/antigravity/ashfall-deadzone/project.godot`
- Create: `/home/antigravity/ashfall-deadzone/scripts/autoload/event_bus.gd`
- Create: `/home/antigravity/ashfall-deadzone/scripts/autoload/game_state.gd`
- Create: `/home/antigravity/ashfall-deadzone/tests/run_tests.gd`
- Create: `/home/antigravity/ashfall-deadzone/tests/test_core_autoloads.gd`

**Interfaces:**
- Produces:
  - `EventBus` autoload signals: `essence_changed(new_amount: int)`, `materials_changed(materials: Dictionary)`, `zone_changed(zone_tier: int, poi_name: String)`, `contract_updated(state: Dictionary)`, `tip_requested(tip_id: String, title: String, body: String)`, `input_mode_changed(is_controller: bool)`, `weapon_fired(weapon_id: String, ammo_in_mag: int, reserve: int)`, `player_damaged(hp: float, armor: float)`, `exfil_state_changed(state: String, time_left: float)`.
  - `GameState` autoload API: `reset_run(mode: String) -> void`, `add_essence(amount: int) -> void`, `spend_essence(amount: int) -> bool`, `add_material(mat_id: String, amount: int) -> void`, `consume_materials(cost: Dictionary) -> bool`, `has_materials(cost: Dictionary) -> bool`.

- [ ] **Step 1: Initialize repository and install Godot 4.7.2-stable Linux headless binary for local testing**

Initialize git in `/home/antigravity/ashfall-deadzone`, copy the spec & plan into `docs/superpowers/`, add `.gitignore` (ignoring `.godot/`, `build/`, `.tools/`), and download Godot 4.7.2-stable Linux x86_64 binary into `.tools/godot`.

- [ ] **Step 2: Write failing core autoload test**

Create `tests/run_tests.gd` (discovers and executes `tests/test_*.gd`, prints pass/fail summary, exits 0 on pass and 1 on fail) and `tests/test_core_autoloads.gd` asserting:
- `GameState.reset_run("extraction")` sets `essence == 500`, `mode == "extraction"`, and all 5 materials (`timber`, `scrap`, `masonry`, `electronics`, `aether`) to `0`.
- `spend_essence(600)` returns `false` and keeps `essence == 500`; `spend_essence(250)` returns `true` and leaves `essence == 250`.
- `consume_materials({"timber": 20, "scrap": 10})` returns `false` when insufficient and does not partially deduct; succeeds atomically when funded.

- [ ] **Step 3: Run test to verify it fails**

Run: `.tools/godot --headless --path /home/antigravity/ashfall-deadzone --script res://tests/run_tests.gd`
Expected: FAIL (missing `project.godot` / autoload scripts).

- [ ] **Step 4: Implement `project.godot`, `event_bus.gd`, and `game_state.gd`**

Configure `project.godot` with `rendering/renderer/rendering_method.mobile="mobile"`, `rendering/rendering_device/driver.ios="metal"`, `application/run/max_fps=120`, `physics/common/physics_ticks_per_second=60`, PlayStation DualSense InputMap actions (`move_forward/back/left/right`, `look_up/down/left/right`, `fire`, `ads`, `reload`, `interact`, `jump`, `crouch`, `sprint`, `melee`, `swap_weapon`, `plate_up`, `tactical`, `lethal`, `build_mode`, `craft_wheel`, `flashlight`, `ammo_cycle`, `tactical_map`, `pause`), and register `EventBus` and `GameState` autoloads.

- [ ] **Step 5: Run tests and commit**

Run: `.tools/godot --headless --path /home/antigravity/ashfall-deadzone --script res://tests/run_tests.gd`
Expected: PASS (0 failures). Commit: `feat: scaffold Godot 4 project, test runner, and core autoloads`.

---

### Task 2: Data Catalogs & Persistent Save / Extraction Economy Engine

**Files:**
- Create: `scripts/data/weapon_catalog.gd`
- Create: `scripts/data/zombie_catalog.gd`
- Create: `scripts/data/craft_catalog.gd`
- Create: `scripts/systems/save_manager.gd`
- Modify: `project.godot` (add `SaveManager` autoload)
- Test: `tests/test_catalogs_and_save.gd`

**Interfaces:**
- Consumes: `GameState`
- Produces:
  - `WeaponCatalog`: `WEAPONS: Dictionary` (13 entries: 12 realistic firearms + `arc_rail_disruptor`), `RARITY_MULTIPLIERS: Array[float]` (`[1.0, 1.5, 2.0, 3.0, 4.0]`), `PAP_COSTS: Array[int]` (`[5000, 10000, 15000]`), `AMMO_MODS: Dictionary`, `compute_damage(weapon_id: String, rarity_idx: int, pap_tier: int, is_crit: bool) -> float`, `get_pap_mag_size(weapon_id: String, pap_tier: int) -> int`.
  - `ZombieCatalog`: `VARIANTS: Dictionary` (10 variants + `abomination_boss`), `get_zone_spawn_table(zone_tier: int) -> Array[Dictionary]`.
  - `CraftCatalog`: `FORT_PIECES: Dictionary`, `TRAPS: Dictionary`, `FIELD_RECIPES: Dictionary`, `PERKS: Dictionary`, `ABILITIES: Dictionary`, `SCHEMATICS: Dictionary`.
  - `SaveManager`: `load_profile(path: String = "user://saves/profile.json") -> Dictionary`, `save_profile(path: String = "user://saves/profile.json") -> bool`, `commit_exfil(run_summary: Dictionary) -> Dictionary`, `commit_death() -> Dictionary`, `craft_schematic(schematic_id: String) -> bool`, `save_endless_deltas(deltas: Dictionary, path: String = "user://saves/endless_world.json") -> bool`, `load_endless_deltas(path: String = "user://saves/endless_world.json") -> Dictionary`.

- [ ] **Step 1: Write failing catalog, save, and Review Focus tests**

In `tests/test_catalogs_and_save.gd`, assert:
- `WeaponCatalog.WEAPONS.size() == 13`, `ZombieCatalog.VARIANTS.size() == 11`, `CraftCatalog.TRAPS.size() == 6`, `CraftCatalog.PERKS.size() == 6`, `CraftCatalog.ABILITIES.size() == 4`.
- `compute_damage("m4_carbine", 4, 3, false)` equals `base_damage * 4.0 * 8.0` (Legendary × PaP III).
- **Review Focus (Corrupted JSON):** `SaveManager.load_profile()` on a malformed/truncated JSON file falls back to valid defaults with 2 unlocked Insured Loadout Slots and does not crash.
- **Review Focus (Zero-weapon soft-lock):** `SaveManager.commit_death()` clears unextracted backpack loot and contraband weapons while preserving both Insured Loadout Slots (`insured_slots.size() == 2`).
- `SaveManager.commit_exfil()` converts excess Essence into XP, banks extracted materials & schematics, and resets PaP/rarity on deployed weapons.
- `SaveManager.craft_schematic("aether_tool_rare")` deducts from `material_bank` with zero cooldown timer and adds the item to `stash`.

- [ ] **Step 2: Run test to verify it fails**

Run: `.tools/godot --headless --path /home/antigravity/ashfall-deadzone --script res://tests/run_tests.gd`
Expected: FAIL.

- [ ] **Step 3: Implement `weapon_catalog.gd`, `zombie_catalog.gd`, `craft_catalog.gd`, and `save_manager.gd`**

Implement all exact spec tables, damage/PaP math, atomic JSON write/read with corruption recovery, MWZ-style death/exfil rules, Material Bank crafting, and Endless chunk-delta persistence. Register `SaveManager` in `project.godot`.

- [ ] **Step 4: Run tests and commit**

Run: `.tools/godot --headless --path /home/antigravity/ashfall-deadzone --script res://tests/run_tests.gd`
Expected: PASS. Commit: `feat: add weapon/zombie/craft catalogs and persistent SaveManager`.

---

### Task 3: Deterministic 1.6 km × 1.6 km Open-World Chunk Streamer & Destructible Props

**Files:**
- Create: `scripts/world/world_config.gd`
- Create: `scripts/world/destructible_prop.gd`
- Create: `scripts/world/chunk_generator.gd`
- Create: `scripts/world/chunk_streamer.gd`
- Test: `tests/test_world_streaming.gd`

**Interfaces:**
- Consumes: `EventBus`, `GameState`, `SaveManager`
- Produces:
  - `WorldConfig`: `WORLD_SIZE: float = 1600.0`, `CHUNK_SIZE: float = 100.0`, `GRID_DIM: int = 16`, `world_to_chunk(pos: Vector3) -> Vector2i`, `get_zone_tier(pos: Vector3) -> int` (1, 2, or 3), `get_poi_at(pos: Vector3) -> String`, `get_escort_route(chunk_coord: Vector2i) -> PackedVector3Array`.
  - `DestructibleProp` (`StaticBody3D`): `prop_id: String`, `chunk_key: String`, `material_id: String`, `yield_amount: int`, `max_hp: float`, `apply_damage(amount: float, hit_pos: Vector3) -> bool`.
  - `ChunkStreamer` (`Node3D`): `update_focus(player_pos: Vector3) -> void`, `record_prop_destroyed(chunk_key: String, prop_id: String) -> void`, `get_chunk_deltas() -> Dictionary`, `load_chunk_deltas(deltas: Dictionary) -> void`, `get_active_chunk_count() -> int`.

- [ ] **Step 1: Write failing world config, chunk streaming, and Review Focus tests**

In `tests/test_world_streaming.gd`, assert:
- `WorldConfig.get_zone_tier(Vector3(0, 0, 0)) == 3` (Ground Zero), `get_zone_tier(Vector3(380, 0, 0)) == 2` (Industrial Core), `get_zone_tier(Vector3(680, 0, 0)) == 1` (Outskirts).
- **Review Focus (Boundary clamping):** `WorldConfig.world_to_chunk(Vector3(-9999, 0, 9999))` clamps cleanly within `[0, 15]` × `[0, 15]`.
- `ChunkStreamer.update_focus(Vector3.ZERO)` keeps at most 25 active chunks (`5×5` window) and preserves destroyed prop IDs in chunk deltas across unload/reload cycles.
- `DestructibleProp.apply_damage()` destroys the prop at `hp <= 0`, awards its `material_id` + `yield_amount` via `GameState`, and records destruction in `ChunkStreamer`.

- [ ] **Step 2: Run test to verify it fails**

Run: `.tools/godot --headless --path /home/antigravity/ashfall-deadzone --script res://tests/run_tests.gd`
Expected: FAIL.

- [ ] **Step 3: Implement `world_config.gd`, `destructible_prop.gd`, `chunk_generator.gd`, and `chunk_streamer.gd`**

Build deterministic chunk layouts for all 8 POIs (Suburbs, Highway Overpass, Quarry, Fuel Depot, Industrial Foundry, Hospital, Military Checkpoint, Ground Zero Crater) with batched static building shells, procedural PBR materials, destructible props/barricades/vehicles/Aether crystals, interactive stations (Contracts, Buy Stations, Pack-a-Punch I–III, Perk Machines, Exfil Beacons), and dynamic time-of-day lighting + exponential distance fog.

- [ ] **Step 4: Run tests and commit**

Run: `.tools/godot --headless --path /home/antigravity/ashfall-deadzone --script res://tests/run_tests.gd`
Expected: PASS. Commit: `feat: add deterministic 256-chunk open world streamer and destructible props`.

---

### Task 4: First-Person Controller, DualSense Input & Gunplay System

**Files:**
- Create: `scripts/player/input_device_tracker.gd`
- Create: `scripts/player/fps_controller.gd`
- Create: `scripts/player/weapon_controller.gd`
- Test: `tests/test_player_and_gunplay.gd`

**Interfaces:**
- Consumes: `EventBus`, `GameState`, `WeaponCatalog`, `DestructibleProp`
- Produces:
  - `InputDeviceTracker`: `is_controller_active: bool`, `set_controller_active(active: bool) -> void`, `get_prompt(action: String) -> String` (returns PlayStation glyphs `□`, `△`, `○`, `✕`, `L2`, `R2`, `D-Pad Up`, etc. when controller active, or touch labels otherwise).
  - `FPSController` (`CharacterBody3D`): `hp: float`, `max_hp: float`, `armor: float`, `max_armor: float`, `apply_stick_curve(raw: Vector2, deadzone: float, expo: float) -> Vector2`, `compute_aim_assist_factor(target_angle_deg: float, is_ads: bool) -> float`, `take_damage(amount: float) -> void`, `insert_armor_plate() -> bool`, `trigger_rumble(weak: float, strong: float, duration: float) -> void`.
  - `WeaponController` (`Node3D`): `equip_loadout(primary_id: String, secondary_id: String) -> void`, `fire_shot() -> Dictionary`, `reload() -> bool`, `upgrade_pap(target_tier: int) -> bool`, `upgrade_rarity(target_rarity: int) -> bool`, `set_ammo_mod(mod_id: String) -> void`, `melee_harvest_swing() -> bool`.

- [ ] **Step 1: Write failing input, aim assist, and gunplay tests**

In `tests/test_player_and_gunplay.gd`, assert:
- **Review Focus (Controller switch):** `InputDeviceTracker.set_controller_active(true)` returns `"□"` for `"interact"` and `"D-Pad Up"` for `"build_mode"`; `set_controller_active(false)` switches to touch labels and emits `input_mode_changed`.
- `FPSController.apply_stick_curve(Vector2(0.05, 0.0), 0.12, 2.0)` returns `Vector2.ZERO` (deadzone filters drift); full deflection returns unit length.
- `FPSController.take_damage(50.0)` absorbs damage into `armor` first before reducing `hp`.
- `WeaponController` fires, decrements magazine, reloads from reserve, doubles damage & expands mag on `upgrade_pap(1)`, and applies `ammo_mod` tags.

- [ ] **Step 2: Run test to verify it fails**

Run: `.tools/godot --headless --path /home/antigravity/ashfall-deadzone --script res://tests/run_tests.gd`
Expected: FAIL.

- [ ] **Step 3: Implement `input_device_tracker.gd`, `fps_controller.gd`, and `weapon_controller.gd`**

Implement full 120fps FPS movement (walk, sprint, tactical sprint, crouch/slide, jump/mantle), controller aim slowdown + subtle rotational assist, DualSense vibration (`Input.start_joy_vibration`), procedural 3D first-person weapon viewmodels with ADS lerp, recoil kick, shell/muzzle flash VFX, and melee harvest swings.

- [ ] **Step 4: Run tests and commit**

Run: `.tools/godot --headless --path /home/antigravity/ashfall-deadzone --script res://tests/run_tests.gd`
Expected: PASS. Commit: `feat: add 120fps FPS controller, PlayStation DualSense support, and weapon system`.

---

### Task 5: Grid Fortifications, 6 Tactical Traps & 3 m Flow-Field AI Pathing

**Files:**
- Create: `scripts/ai/flow_field_grid.gd`
- Create: `scripts/building/trap_actor.gd`
- Create: `scripts/building/build_grid_manager.gd`
- Test: `tests/test_building_and_flowfield.gd`

**Interfaces:**
- Consumes: `EventBus`, `GameState`, `CraftCatalog`, `WorldConfig`, `ChunkStreamer`
- Produces:
  - `FlowFieldGrid`: `CELL_SIZE: float = 3.0`, `world_to_cell(pos: Vector3) -> Vector2i`, `set_cell_wall(cell: Vector2i, hp: float, piece_id: String) -> void`, `clear_cell_wall(cell: Vector2i) -> void`, `rebuild_around(target_pos: Vector3, radius_cells: int = 24) -> void`, `sample_direction(pos: Vector3) -> Dictionary` (`{"dir": Vector3, "breach_piece_id": String}`).
  - `TrapActor` (`Area3D`): `trap_id: String`, `charges: int`, `evaluate_targets(zombies: Array) -> Array[Dictionary]`.
  - `BuildGridManager` (`Node3D`): `snap_to_grid(pos: Vector3) -> Vector3`, `place_piece(piece_type: String, world_pos: Vector3, yaw_step: int, tier: int) -> String`, `upgrade_piece(piece_id: String) -> bool`, `damage_piece(piece_id: String, amount: float) -> bool`, `place_trap(trap_id: String, host_piece_id: String) -> bool`, `export_chunk_deltas() -> Dictionary`, `import_chunk_deltas(deltas: Dictionary) -> void`.

- [ ] **Step 1: Write failing fortification, trap, and Review Focus flow-field tests**

In `tests/test_building_and_flowfield.gd`, assert:
- `BuildGridManager.place_piece("full_wall", Vector3(4.2, 0, 5.1), 0, 0)` snaps to 3 m grid, deducts Timber, registers wall in `FlowFieldGrid`, and `upgrade_piece()` advances Wood → Stone → Metal.
- `FlowFieldGrid.sample_direction()` routes zombies around a partial wall through an open doorway (trap tunnel).
- **Review Focus (Blocked fortification wall-off deadlock):** When walls form a closed ring around the target, `FlowFieldGrid.sample_direction()` still terminates cleanly and returns a non-empty `breach_piece_id` pointing to the lowest-HP wall segment.
- **Review Focus (Boundary safety):** `FlowFieldGrid.world_to_cell()` and `sample_direction()` at world edges (`±800 m`) never crash or index out of bounds.

- [ ] **Step 2: Run test to verify it fails**

Run: `.tools/godot --headless --path /home/antigravity/ashfall-deadzone --script res://tests/run_tests.gd`
Expected: FAIL.

- [ ] **Step 3: Implement `flow_field_grid.gd`, `trap_actor.gd`, and `build_grid_manager.gd`**

Implement fast BFS/Dijkstra 3 m local flow-field (with breach-cost traversal for walled-off forts), all 6 tactical traps, ghost placement preview in Build Mode, and chunk-delta serialization for Endless persistence.

- [ ] **Step 4: Run tests and commit**

Run: `.tools/godot --headless --path /home/antigravity/ashfall-deadzone --script res://tests/run_tests.gd`
Expected: PASS. Commit: `feat: add 3m grid fortification builder, 6 tactical traps, and flow-field pathing`.

---

### Task 6: Pooled Zombie AI System (10 Variants + Zone III Abomination Boss)

**Files:**
- Create: `scripts/ai/zombie_actor.gd`
- Create: `scripts/ai/zombie_pool.gd`
- Test: `tests/test_zombie_pool.gd`

**Interfaces:**
- Consumes: `EventBus`, `ZombieCatalog`, `FlowFieldGrid`, `BuildGridManager`
- Produces:
  - `ZombieActor` (`CharacterBody3D`): `variant_id: String`, `hp: float`, `armor: float`, `is_active: bool`, `activate(variant_id: String, spawn_pos: Vector3, zone_tier: int) -> void`, `deactivate() -> void`, `apply_hit(damage: float, is_crit: bool, ammo_mod: String) -> Dictionary`, `get_tick_interval(dist_to_player: float) -> float`.
  - `ZombiePool` (`Node3D`): `preallocate(count: int = 48) -> void`, `spawn_zombie(variant_id: String, pos: Vector3, zone_tier: int) -> ZombieActor`, `get_active_count() -> int`, `despawn_far(player_pos: Vector3, max_dist: float = 120.0) -> int`.

- [ ] **Step 1: Write failing zombie pool and variant behavior tests**

In `tests/test_zombie_pool.gd`, assert:
- `ZombiePool.preallocate(48)` creates 48 inactive actors; spawning 40 activates 40 without extra allocations; `despawn_far()` recycles actors beyond 120 m back into the pool.
- `get_tick_interval(20.0) < get_tick_interval(70.0)` (distance-tiered AI tick rate for 120fps).
- Armored Riot mitigates body shots until armor breaks or Shatter Blast hits; Bloater returns explosion AoE payload on death; Acid Spitter/Mangler/Disciple flag `can_hit_elevated == true`.

- [ ] **Step 2: Run test to verify it fails**

Run: `.tools/godot --headless --path /home/antigravity/ashfall-deadzone --script res://tests/run_tests.gd`
Expected: FAIL.

- [ ] **Step 3: Implement `zombie_actor.gd` and `zombie_pool.gd`**

Build distinct procedural PBR zombie silhouettes & glowing eyes/weakpoints for all 10 variants + the multi-head Abomination boss, pooled spawning, flow-field steering + wall bashing, ranged attacks against elevated players, and ammo-mod status effects (burn, freeze, stun, shatter).

- [ ] **Step 4: Run tests and commit**

Run: `.tools/godot --headless --path /home/antigravity/ashfall-deadzone --script res://tests/run_tests.gd`
Expected: PASS. Commit: `feat: add pooled 120fps zombie AI with 10 variants and Zone III boss`.

---

### Task 7: Contracts, Perks, Field Abilities, Storm & Exfil Sequence

**Files:**
- Create: `scripts/systems/contract_manager.gd`
- Create: `scripts/systems/ability_manager.gd`
- Create: `scripts/systems/match_manager.gd`
- Test: `tests/test_contracts_and_match.gd`

**Interfaces:**
- Consumes: `EventBus`, `GameState`, `CraftCatalog`, `SaveManager`, `ZombiePool`, `WorldConfig`
- Produces:
  - `ContractManager` (`Node`): `start_contract(contract_type: String, zone_tier: int, origin: Vector3) -> bool`, `report_progress(delta: float) -> void`, `cancel_contract() -> void`, `active_contract: Dictionary`.
  - `AbilityManager` (`Node`): `buy_perk(perk_id: String) -> bool`, `has_perk(perk_id: String) -> bool`, `equip_ability(ability_id: String) -> void`, `add_charge(kills: int) -> void`, `activate_ability() -> bool`.
  - `MatchManager` (`Node`): `start_match(mode: String) -> void`, `tick_match(delta: float) -> void`, `call_exfil(beacon_pos: Vector3) -> bool`, `complete_exfil() -> Dictionary`, `handle_player_death() -> Dictionary`.

- [ ] **Step 1: Write failing contract, ability, and match/exfil tests**

In `tests/test_contracts_and_match.gd`, assert:
- All 6 contract types (`bounty`, `holdout`, `spore_purge`, `safe_crack`, `stronghold`, `escort`) start, track progress to 100%, pay zone-scaled Essence, and spawn Reward Rift loot.
- `AbilityManager.buy_perk("juggernog")` deducts Essence and grants perk once (no duplicate purchase); `activate_ability()` requires 100% charge and resets to 0%.
- `MatchManager.start_match("extraction")` counts down 2,700s (45 min) then expands Aether Storm; `call_exfil()` starts 45s exfil defense countdown; `start_match("endless")` never triggers storm.

- [ ] **Step 2: Run test to verify it fails**

Run: `.tools/godot --headless --path /home/antigravity/ashfall-deadzone --script res://tests/run_tests.gd`
Expected: FAIL.

- [ ] **Step 3: Implement `contract_manager.gd`, `ability_manager.gd`, and `match_manager.gd`**

Implement all 6 contract state machines, 6 Perk Sodas, 4 Field Abilities, Exfil Chopper arrival/boarding sequence, and Endless Free-Roam auto-save hooks.

- [ ] **Step 4: Run tests and commit**

Run: `.tools/godot --headless --path /home/antigravity/ashfall-deadzone --script res://tests/run_tests.gd`
Expected: PASS. Commit: `feat: add 6 contracts, perks, field abilities, storm, and exfil loop`.

---

### Task 8: Controller-First HUD, Menus, Crafting Radial & Contextual Tips System

**Files:**
- Create: `scripts/ui/tips_manager.gd`
- Create: `scripts/ui/hud_controller.gd`
- Create: `scripts/ui/menu_controller.gd`
- Test: `tests/test_tips_and_ui.gd`

**Interfaces:**
- Consumes: `EventBus`, `GameState`, `SaveManager`, `InputDeviceTracker`, `WeaponCatalog`, `CraftCatalog`, `WorldConfig`
- Produces:
  - `TipsManager` (`Node`): `LOADING_TIPS: Array[String]` (25+ tips), `GUIDE_SECTIONS: Dictionary`, `trigger_contextual_tip(tip_id: String) -> Dictionary` (fires once per profile/session unless forced, formats prompts for active controller/touch mode), `get_random_loading_tip() -> String`, `get_interaction_hint(action_label: String, action_name: String) -> String`.
  - `HUDController` (`CanvasLayer`): `set_interaction_prompt(text: String) -> void`, `toggle_build_bar(active: bool) -> void`, `toggle_craft_radial(active: bool) -> void`, `show_tip_card(title: String, body: String) -> void`.
  - `MenuController` (`CanvasLayer`): `open_main_menu() -> void`, `open_loadout_stash() -> void`, `open_tactical_map() -> void`, `open_pause_menu() -> void`, `open_survival_guide() -> void`.

- [ ] **Step 1: Write failing tips and UI controller tests**

In `tests/test_tips_and_ui.gd`, assert:
- `TipsManager.LOADING_TIPS.size() >= 25`.
- `TipsManager.trigger_contextual_tip("first_zone2")` emits `tip_requested` once and does not spam on repeat calls.
- `TipsManager.get_interaction_hint("Pack-a-Punch Tier I (5,000)", "interact")` includes `"□"` when controller is active and `"Tap"` when touch is active.
- `MenuController` builds valid focusable control trees for Main Menu, Loadout/Stash, Pause, and Controls & Survival Guide without errors.

- [ ] **Step 2: Run test to verify it fails**

Run: `.tools/godot --headless --path /home/antigravity/ashfall-deadzone --script res://tests/run_tests.gd`
Expected: FAIL.

- [ ] **Step 3: Implement `tips_manager.gd`, `hud_controller.gd`, and `menu_controller.gd`**

Build clean, high-contrast tactical HUD (HP/Armor, Ammo/Rarity/PaP/Mod, Essence & 5 Materials, Zone Minimap, Contract Tracker, Build Mode live control bar, Field Crafting Radial, dismissible Tip Cards, Touch fallback overlay) and 100% D-pad/stick-navigable menus including the **Controls & Survival Guide** tab.

- [ ] **Step 4: Run tests and commit**

Run: `.tools/godot --headless --path /home/antigravity/ashfall-deadzone --script res://tests/run_tests.gd`
Expected: PASS. Commit: `feat: add controller-first HUD, menus, radial crafting, and contextual tips system`.

---

### Task 9: Offline `.pck` Asset Pack Manager & Main Scene Integration

**Files:**
- Create: `scripts/systems/pack_manager.gd`
- Create: `scripts/main.gd`
- Create: `scenes/main.tscn`
- Modify: `project.godot` (set `run/main_scene="res://scenes/main.tscn"` and `PackManager` autoload)
- Test: `tests/test_pack_manager_and_boot.gd`

**Interfaces:**
- Consumes: All previous systems
- Produces:
  - `PackManager` (`Node`): `PACKS_DIR: String = "user://packs"`, `parse_manifest(json_text: String) -> Array[Dictionary]`, `verify_sha256(file_path: String, expected_hex: String) -> bool`, `list_installed_packs() -> Array[String]`, `mount_installed_packs() -> int`, `fetch_manifest_async(url: String) -> void`, `download_pack_async(pack_meta: Dictionary) -> void`.

- [ ] **Step 1: Write failing PackManager & main scene boot tests**

In `tests/test_pack_manager_and_boot.gd`, assert:
- **Review Focus (Corrupted/offline manifest):** `PackManager.parse_manifest("{bad json")` returns `[]` cleanly without crashing.
- `PackManager.verify_sha256()` validates a test file against its true SHA-256 hex digest and rejects a mismatched digest.
- `scenes/main.tscn` instantiates cleanly in headless mode with all child managers wired (`ChunkStreamer`, `FPSController`, `WeaponController`, `BuildGridManager`, `ZombiePool`, `ContractManager`, `AbilityManager`, `MatchManager`, `HUDController`, `MenuController`, `TipsManager`).

- [ ] **Step 2: Run test to verify it fails**

Run: `.tools/godot --headless --path /home/antigravity/ashfall-deadzone --script res://tests/run_tests.gd`
Expected: FAIL.

- [ ] **Step 3: Implement `pack_manager.gd`, `scripts/main.gd`, and `scenes/main.tscn`**

Wire complete gameplay loop in `scenes/main.tscn` + `scripts/main.gd`, mount any local `.pck` packs offline at boot, and expose Pack Manager UI inside the Main Menu ("Content Packs & Updates").

- [ ] **Step 4: Run full headless test suite and commit**

Run: `.tools/godot --headless --path /home/antigravity/ashfall-deadzone --script res://tests/run_tests.gd`
Expected: PASS (all test files green). Commit: `feat: add offline .pck PackManager and wire full main game scene`.

---

### Task 10: iOS 120fps Export Preset, Free GitHub Actions Unsigned `.ipa` Pipeline & Release

**Files:**
- Create: `export_presets.cfg`
- Create: `scripts/ci/patch_ios_plist.py`
- Create: `.github/workflows/build-ios.yml`
- Create: `manifest.json` (initial v0.1 pack manifest template)
- Create: `README.md` (sideloading instructions for SideStore / AltStore / Sideloadly + PlayStation controller setup)

**Interfaces:**
- Consumes: Complete Godot 4.7.2 project
- Produces: Public GitHub repository `rafidtalukder07/ashfall-deadzone` with passing CI workflow producing `AshfallDeadzone-v0.1.0-unsigned.ipa` + `manifest.json` on GitHub Releases.

- [ ] **Step 1: Write `export_presets.cfg`, `patch_ios_plist.py`, `manifest.json`, `README.md`, and `.github/workflows/build-ios.yml`**

Configure `export_presets.cfg` for iOS (`com.deadzone.ashfall`, Metal, Landscape). `patch_ios_plist.py` injects `CADisableMinimumFrameDurationOnPhone=true` (unlocks 120fps ProMotion), `GCSupportsControllerUserInteraction=true`, and `UIFileSharingEnabled=true` into the exported Xcode project's `Info.plist`. Workflow `.github/workflows/build-ios.yml` runs:
1. `test` job on `ubuntu-latest`: runs headless GDScript test suite (`tests/run_tests.gd`).
2. `build-ios` job on free `macos-latest`: caches & installs Godot 4.7.2-stable + iOS export templates, runs `godot --headless --import`, exports Xcode project, runs `patch_ios_plist.py`, builds unsigned `.app` via `xcodebuild CODE_SIGNING_ALLOWED=NO`, zips `Payload/*.app` into `AshfallDeadzone-unsigned.ipa`, and publishes to a GitHub Release on tags (`v*`) or manual `workflow_dispatch`.

- [ ] **Step 2: Verify `patch_ios_plist.py` and full local test suite**

Run `python3 -m unittest` / smoke test on `patch_ios_plist.py` with a sample plist, and run `.tools/godot --headless --path /home/antigravity/ashfall-deadzone --script res://tests/run_tests.gd`.
Expected: PASS.

- [ ] **Step 3: Commit, create public GitHub repo `rafidtalukder07/ashfall-deadzone`, push, and trigger CI build**

Create public repo via `gh repo create rafidtalukder07/ashfall-deadzone --public --source=. --push`, push tag `v0.1.0`, and verify the GitHub Actions `test` + `build-ios` workflow succeeds and publishes `AshfallDeadzone-unsigned.ipa` to the GitHub Release!
