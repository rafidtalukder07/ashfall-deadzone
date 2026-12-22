# Design Document: Ashfall: Deadzone (Working Title)

**Date:** 2026-12-22
**Target Platform:** iPhone 17 Pro (A19 Pro, 12 GB RAM, 120Hz ProMotion) — iOS 26+
**Engine & Renderer:** Godot 4.7.2-stable (or 4.8-stable) with native iOS **Metal (`mobile`)** renderer
**Distribution:** 100% Free — Public GitHub Repository → Free `macos-latest` GitHub Actions Runner → Unsigned `.ipa` + Downloadable `.pck` Asset Packs on GitHub Releases → Sideloaded via SideStore / AltStore / Sideloadly

---

## 1. Intent & Vision

Build a **deep, realistic-feeling, first-person open-world 3D zombie survival & extraction shooter** engineered specifically to run at **120fps** on an **iPhone 17 Pro** with native **PlayStation (DualSense / DualShock) controller support**.

The game blends two proven gameplay pillars into one cohesive loop:
1. **COD: MW3 Zombies (MWZ) Gunplay & Open-World Extraction Backbone:** Tight, weighty first-person gunplay across a large open world divided into escalating concentric **Threat Zones**, driven by **Contracts**, **Essence** currency, **Pack-a-Punch (Tiers I–III)**, weapon rarities, perk sodas, field abilities, special zombie elites, and high-stakes **Exfil** runs that feed a persistent stash and schematic progression system.
2. **Fortnite: Save the World (STW) Deep Destruction, Harvesting & Fortification:** Destructible world props and structures that break down into tiered crafting materials, **field crafting** (ammo, armor plates, gadgets, blueprints, traps), and **tactical grid-snapped fortifications & trap tunnels** that dynamically reshape zombie pathfinding during holdouts, boss fights, and exfils.

The project is architected from day one for **continuous free updates**: code/system updates ship as a small unsigned `.ipa` (<150 MB), while high-resolution PBR asset packs, new regions, weapons, and audio ship as offline-cached `.pck` packs hosted for free on GitHub Releases.

---

## 2. Goals, Non-Goals, and Anti-Goals

### Goals
* **Locked 120fps on iPhone 17 Pro:** Native Metal renderer, chunk-based world streaming, aggressive LODs, GPU instancing (`MultiMeshInstance3D`), pooled projectiles/zombies/VFX, and tuned shadow/light budgets.
* **Console-Grade Controller FPS Feel:** Full PlayStation DualSense / DualShock layout out of the box (including aim slowdown + subtle rotational aim assist, deadzone/sensitivity curves, controller rumble, and 100% controller-navigable menus), plus a clean touch-control fallback.
* **Deep Replayability (Anti-Boredom Loop):** Multi-zone open world, 6+ contract types, 12+ realistic firearms at v0.1 with 5 rarities + 3 Pack-a-Punch tiers + 4 elemental ammo mods, 10+ zombie variants + zone bosses, destructible harvesting, 6 craftable tactical traps, 6 perks, 4 field abilities, and persistent Stash/Schematic/Mastery progression.
* **100% Free & Offline-Capable:** Zero paid Apple Developer account, zero paid CI runners, zero paid servers. After optional first-launch `.pck` pack downloads, the entire game runs **100% offline** (including Airplane Mode) and preserves saves and downloaded packs across 7-day sideload refreshes.

### Non-Goals
* Online PvP, live matchmaking servers, or paid cloud backends (v0.1–v0.x is offline solo-first; local LAN co-op is a possible future update).
* Paid Apple Developer entitlements: Game Center, iCloud sync, Push Notifications, In-App Purchases, or `Increased Memory Limit`.
* Hand-sculpted AAA mocap assets in v0.1 (v0.1 uses realistic modular PBR geometry + procedural PBR textures + CC0 assets, with high-detail CC0 PBR `.pck` packs layered in via the updater).

### Anti-Goals (Failure Modes to Prevent)
* **Frame drops / shader stutter:** No unpooled enemy spawns, no runtime shader compilation hitches during combat, and no full-map navmesh rebuilds on structure placement.
* **Clunky controller UX:** No screen requiring touch input when a controller is connected; no uncalibrated stick drift or stiff aiming.
* **Oversized `.ipa`:** Core `.ipa` must stay **under 150 MB** so SideStore/AltStore/Sideloadly sign and refresh it in seconds without timing out.
* **Empty sandbox:** Even v0.1 must deliver the complete, satisfying loop (Drop-in → Loot/Harvest/Craft → Contracts → Upgrade → Exfil → Persistent Stash).

---

## 3. Technical Constraints

* **Free GitHub Actions (`macos-latest`):** Public repository required for unlimited free standard Apple Silicon runner minutes (~14 GB free build disk, 7 GB runner RAM). Larger/Pro runners are billed even on public repos and must not be used.
* **Unsigned `.ipa` Signing:** CI builds with `CODE_SIGNING_ALLOWED=NO` and packages `Payload/<App>.app` into an unsigned `.ipa` attached to GitHub Releases. The user signs with a free Apple ID via SideStore / AltStore / Sideloadly (7-day refresh cycle, consistent Bundle ID `com.deadzone.ashfall` so iOS preserves `user://` data across updates/refreshes).
* **iOS Storage & Backup:** Downloaded `.pck` packs and saves live under `user://` (`Application Support`). Asset pack directories must be excluded from iCloud backup (`isExcludedFromBackup`).
* **Active RAM Ceiling:** Without `Increased Memory Limit`, iPhone 17 Pro allows ~5–6 GB per app before Jetsam termination. Target **1.5–3.0 GB peak active RAM** via chunk unloading and texture streaming.
* **GitHub File Limits:** Individual files in Git < 100 MB; GitHub Release assets up to **2 GiB per `.pck` file** (up to 1,000 assets per release, unlimited free bandwidth).

---

## 4. Approaches Considered

| Approach | Summary | Trade-Offs | Decision |
| :--- | :--- | :--- | :--- |
| **1. Godot 4 + Metal (`mobile`) + `.pck` Packs** | Full 3D engine with native Metal on iOS, `NavigationServer3D`, PBR pipeline, chunk streaming, and native `ProjectSettings.load_resource_pack()` for offline `.pck` updates. | ~6–10 min CI builds on `macos-latest`; DualSense adaptive triggers (resistance) require an optional future native iOS plugin (standard controls + rumble work natively). | **Selected** — purpose-built for a large, deep, continuously updated 3D open-world FPS. |
| **2. Pure Native Swift + Metal / SceneKit** | 100% Apple-native Xcode project with direct `GameController` (adaptive triggers) and ~2 min CI builds. | SceneKit is aging; requires hand-rolling navmesh pathfinding, LOD streaming, skeletal blending, destruction physics, and level tooling from scratch. | Rejected — engine plumbing would consume time needed for gameplay depth. |
| **3. Unity Personal / Unreal Engine** | Commercial 3D engines. | Unity requires awkward CI license activation and tight runner disk; Unreal exceeds free GitHub runner disk/RAM limits. | Rejected — incompatible with a clean 100% free GitHub CI workflow. |

---

## 5. Game Design & Core Architecture

### 5.1 Open-World Map & Concentric Threat Zones
* **Map Size & Layout (v0.1 — Settled Call):** **1,600 m × 1,600 m fixed, deterministic open world** (like MWZ's Urzikstan) divided into **16 × 16 = 256 streamed chunks (100 m × 100 m each)**, loading a 5×5 active neighborhood around the player with distant low-poly impostors/terrain LODs. A fixed world guarantees pre-baked chunk navigation, reliable *Escort Extractor* road splines, clean v0.2 `.pck` visual upgrades, and zero runtime navmesh rebaking hitches at 120fps.
* **Three Concentric Threat Zones:**
  * **Zone I — The Outskirts (Outer Ring, Gray/Green):** Suburban neighborhoods, gas stations, highway overpass, forest edge. Standard zombies, abundant Timber/Scrap harvesting, Pack-a-Punch Tier I (5,000 Essence), safe starting contracts.
  * **Zone II — Industrial Core (Middle Ring, Amber):** Oil refinery, rail yard, hospital, concrete warehouses, fortified checkpoints. Faster/armored zombies, special elites (Spitters, Bloaters, Manglers), Electronics/Masonry harvesting, Pack-a-Punch Tier II (10,000 Essence), higher-tier loot & schematics.
  * **Zone III — Ground Zero Quarantine (Center, Red):** Collapsed downtown skyline, military command bunker, glowing Aether crater. Sprinting armored hordes, Stalkers, Disciples, Mega Abomination boss, Aether Shard crystals, Pack-a-Punch Tier III (15,000 Essence), Legendary schematics & Wonder Weapon parts.
* **Atmospheric Realism:** Gritty post-outbreak visual palette, volumetric-style exponential distance fog, dynamic time-of-day cycle (overcast dusk → night with tactical weapon flashlight → dawn), directional sunlight with cascaded shadows (tuned for 120fps), and ambient spatial soundscapes.

### 5.2 First-Person Gunplay & PlayStation Controller Controls
* **FPS Feel:** Weighty recoil kicks + visual camera punch, ADS zoom with FOV transition & sight alignment, dynamic crosshair bloom, hitmarkers (white body / red crit / blue armor break), shell ejection, muzzle flash dynamic light, tactical sprint, crouch-slide, ledge mantle, and armor plate insertion.
* **PlayStation DualSense / DualShock Default Mapping (COD-familiar):**
  * **Left Stick / L3:** Move / Sprint (double-tap or hold for Tactical Sprint)
  * **Right Stick / R3:** Look (with configurable deadzone, response curve, ADS sensitivity, and controller aim assist) / Melee & Quick-Harvest Swing
  * **L2 / R2:** Aim Down Sights (ADS) / Fire
  * **L1 / R1:** Tactical Equipment (Flash/Decoy/Cryo) / Lethal Equipment (Frag/Semtex/C4)
  * **L1 + R1:** Activate Field Ability
  * **Cross (X):** Jump / Mantle
  * **Circle (O):** Crouch / Hold to Prone / Tap while sprinting to Slide
  * **Square (□):** Reload / Hold to Interact (Contracts, Buy Stations, Loot, Pack-a-Punch, Harvest)
  * **Triangle (△):** Swap Primary/Secondary Weapon / Hold to Insert Armor Plate
  * **D-Pad Up:** Toggle **Build / Fortification Mode** (switches shoulder buttons to Wall / Ramp / Floor / Trap & Material tier)
  * **D-Pad Right:** Open **Field Crafting Radial Wheel** (craft Ammo, Plates, Traps, Gadgets on the fly)
  * **D-Pad Down:** Ping / Toggle Tactical Flashlight
  * **D-Pad Left:** Cycle Ammo / Fire Mode
  * **Touchpad / Share:** Open Full Tactical Map (Threat Zones, Contracts, Buy Stations, Pack-a-Punch, Exfils)
  * **Options:** Pause / Loadout / Settings
* **Touch Controls Fallback:** Automatically shown only when no controller is connected; hides cleanly as soon as a PlayStation controller is detected.

### 5.3 Deep Weapon Roster & Upgrade Progression (v0.1 Launch Set: 12 Weapons)
* **Classes:**
  * *Assault Rifles:* M4-style Tactical Carbine, AK-pattern Heavy Rifle, Burst Bullpup
  * *SMGs:* Compact 9mm PDW, High-ROF Vector-style SMG
  * *Shotguns:* Pump Tactical 12ga, Semi-Auto Breacher
  * *Marksman / Sniper:* Semi-Auto DMR, Bolt-Action Anti-Materiel Rifle
  * *LMG:* Belt-Fed Squad Automatic Weapon
  * *Sidearms:* Tactical 9mm Pistol, Heavy .44 Revolver
  * *Wonder Prototype (Zone III / Schematic):* **Arc-Rail Disruptor** (chain-lightning piercing energy rifle)
* **Layered Weapon Power (MWZ-style):**
  1. **5 Rarities:** Common (1.0×) → Uncommon (1.5×) → Rare (2.0×) → Epic (3.0×) → Legendary (4.0×), upgradeable via found/crafted **Aether Tools**.
  2. **Pack-a-Punch Tiers I / II / III:** Doubles damage per tier, expands magazine & reserve ammo, adds custom tracer/muzzle VFX and punchy audio pitch shift.
  3. **4 Elemental Ammo Mods:** *Napalm Burst* (burn DoT), *Cryo Freeze* (slow/shatter), *Dead Wire* (chain stun), *Shatter Blast* (armor destruction).
  4. **Crafting & Blueprints:** Extract weapon schematics to craft upgraded starting loadouts in your pre-deployment Stash.

### 5.4 Destruction, Harvesting, Crafting & Fortifications (Fortnite STW Pillar)
* **Destructibility Scope (Settled Call):** Major world building outer shells are batched static geometry (preserving occlusion culling and 120fps), while **world props, interior/exterior barricades, doors, fences, vehicles, crates, streetlamps, electrical boxes, generators, and Aether crystal clusters** are fully destructible with HP, hit-flash/crack feedback, debris particle bursts, and drop **5 Material Types**:
  * **Timber** (wood structures, quick barricades)
  * **Scrap Metal** (reinforced structures, ammo, traps)
  * **Masonry** (heavy stone walls, blast resistance)
  * **Electronics** (electric traps, turrets, field upgrades)
  * **Aether Shards** (high-tier crafting, Aether tools, Wonder Weapon ammo)
* **Grid-Snapped Fortification System (3 m × 3 m Grid):**
  * **Pieces:** Full Wall, Half-Wall (shoot-over cover), Ramp/Stairs, Floor/Ceiling.
  * **3 Upgrade Tiers per Piece:** Wood → Reinforced Stone → Welded Steel (can be upgraded or repaired in place using materials).
  * **6 Tactical Traps (snap onto floors/walls/ceilings):**
    1. *Floor Spikes* (continuous bleed + slow)
    2. *Ceiling Electric Field* (AoE shock zaps hordes underneath)
    3. *Wall Launcher* (knocks zombies back into kill-zones)
    4. *Auto-Sentry Turret* (tracks & shreds targets, consumes Scrap)
    5. *Cryo Freeze Pad* (freezes elites solid for easy headshots)
    6. *Barbed Wire / C4 Mine* (choke-point denial)
* **Smart Zombie Pathing Around Forts (Settled Call):** Built structures update a fast **3 m ground-plane flow-field/cost grid** layered on top of static chunk navmeshes (zero runtime navmesh rebaking, protecting 120fps). Zombies naturally funnel through open trap tunnels; if walled off or if the player climbs elevated ramps/towers, ground zombies bash the lowest-HP supporting walls/ramps while **Acid Spitters, Heavy Manglers, and Aether Disciples** attack elevated players directly.
* **Fortification & Destruction Persistence (Settled Call):** Per-chunk deltas (placed pieces, upgrade tiers, HP, trap state, destroyed prop IDs) are tracked in memory across chunk unloads within every match, and serialized to `user://saves/endless_world.json` in **Endless Free-Roam** so mega-forts survive app restarts.

### 5.5 Zombie Variants & AI (v0.1 Launch Set: 10 Variants + 1 Zone III Boss)
All zombies run on a **pooled actor system** with distance-tiered AI tick rates (full physics/animation within 40 m, simplified steering 40–100 m, despawn/re-pool beyond 120 m) to guarantee **120fps** even with 40+ active enemies:
1. **Shambler** (Zone I baseline)
2. **Sprinter** (fast flanker, Zone II/III)
3. **Crawler** (low profile, created by leg shots/explosions)
4. **Armored Riot** (ballistic helmet/vest — requires headshots, armor-piercing, or Shatter Blast)
5. **Acid Spitter** (ranged corrosive lob, forces movement out of static cover/towers)
6. **Bloater** (explodes on death in toxic/blast radius; damages nearby zombies if popped smartly)
7. **Shield Brute** (heavy frontal damage reduction; slams fortifications for high structure damage)
8. **Stalker Mimic** (disguises near loot chests, lunges at close range)
9. **Heavy Mangler** (armored elite with chargeable plasma cannon weak-point on arm)
10. **Aether Disciple** (floats, buffs nearby zombies, drains player health until interrupted)
11. **Zone III Boss — The Abomination** (multi-head glowing weak-point juggernaut with charge attack & laser sweep; drops Legendary Schematics)

### 5.6 Contracts, Perks, Abilities & Extraction Loop
* **6 Contract Types** (activated via radio terminals scattered across all 3 zones, paying Essence + Reward Rift loot):
  1. **Elimination Bounty:** Hunt a named High-Value Target elite in the zone.
  2. **Outlast / Holdout:** Activate a signal jammer inside a building and survive waves until 100% upload (prime spot for building traps & barricades!).
  3. **Spore Purge:** Place inhibitor devices on corrupted nests and destroy them while defending against swarm surges.
  4. **Safe Crack:** Drill open a reinforced vault while holding off escalating waves.
  5. **Stronghold Raid:** Clear an infested multi-room compound of cysts and elites for guaranteed high-tier loot chests.
  6. **Escort Extractor:** Protect a moving armored payload drone through zombie ambushes.
* **6 Perk Sodas (Buyable from Perk Machines):** Juggernog (+Max HP), Speed Cola (Fast Reload/Plating), Stamin-Up (Sprint/Slide Speed), Quick Revive (Faster HP Regen + 1 Solo Self-Revive), Deadshot (Crit Damage + Tighter Aim Assist), PhD Flopper (Explosive Immunity + Slide Shockwave).
* **4 Field Abilities (Charge via Kills):** Energy Mine, Frenzied Guard (instant armor refill + AoE taunt), Aether Shroud (short stealth cloak), Healing Aura.
* **Match Structure, Extraction Stakes & Progression (Settled Calls):**
  * **Two Modes on Deployment:**
    * *Extraction Run (Default):* 45-minute deployment before the Aether Storm expands from Ground Zero; call an Exfil Chopper at any green Exfil beacon, survive a 45-second intense exfil horde, and board to extract.
    * *Endless Free-Roam:* No storm timer—explore, build persistent mega-forts (saved to `endless_world.json`), test weapons, and exfil whenever you want.
  * **On Death / Missed Exfil (MWZ-Style Stakes):** Lose unextracted backpack loot, unextracted schematics, and Contraband weapons, while keeping **2 Insured Loadout Slots** (always free to re-equip any unlocked base weapon so you can never be soft-locked).
  * **On Successful Exfil:** Pack-a-Punch tiers, weapon rarities, Perks, and Essence reset between Extraction Runs (preserving per-run escalation), while excess Essence converts to Rank/Mastery XP and extracted **Aether Crystals / Aether Tools / Schematics / Materials** go into your permanent Stash & Material Bank so you can drop into future runs pre-upgraded.
  * **Offline Schematic Crafting:** Unlocked schematics craft pre-deployment gear (Aether Crystals, Aether Tools, Perk Cans, Ammo Mods, Weapon Blueprints) using your **Material Bank**—zero real-time cooldown wait timers.
  * **Architecture Scope (Settled Call):** Pure **single-player local simulation** in v0.1 (no multiplayer netcode overhead, keeping 100% of complexity focused on 120fps gunplay, AI, and depth).
  * **Persistent Local Save (`user://saves/profile.json`):** Stores Player Rank, Unlocked Schematics, Contraband Weapon Stash, Material Bank, Weapon Mastery XP, and Settings.

### 5.7 Contextual Controls & In-Game Tips System
* **Auto-Switching Button Prompts:** All HUD and world prompts automatically display **PlayStation DualSense/DualShock icons** (`L2`, `R2`, `□`, `△`, `○`, `✕`, `D-Pad`, `L1+R1`, `Touchpad`) when a controller is active, and cleanly switch to touch labels if playing without a controller.
* **Contextual Interaction & Mode Hints:**
  * Dynamic bottom-center prompt when looking at interactables (`Hold □ — Activate Bounty Contract`, `Hold □ — Pack-a-Punch Tier I (5,000 Essence)`, `R3 — Harvest Scrap Metal`).
  * Live control bar when entering **Build Mode** (`D-Pad Up`) or **Crafting Radial** (`D-Pad Right`) showing exact piece/trap/upgrade bindings.
* **Smart First-Time & Tactical Tips:**
  * Non-intrusive, dismissible tip cards triggered on key moments (first deployment, first harvest, first Build Mode toggle, entering Zone II/III, low armor plates, first Elite/Boss encounter, Exfil callout, Pack-a-Punch reminder).
  * **Loading Screen Rotating Tips:** Curated pool of 25+ gameplay, combat, trap-tunnel, economy, and controller tips.
  * **Pause Menu "Controls & Survival Guide":** Full interactive controller diagram + searchable/tabbed reference for Threat Zones, Contracts, Traps, Crafting, Perks, and Extraction rules.

---

## 6. Offline `.pck` Asset Pack Updater & 100% Free CI Pipeline

### Asset Split Architecture
* **Core `.ipa` (< 150 MB):** Godot 4 runtime, all GDScript gameplay code, UI, controller/touch input, core procedural/modular PBR materials, essential SFX, and the in-app Pack Manager. **Playable immediately out of the box even without extra packs.**
* **Optional / Expansion `.pck` Packs (Hosted on GitHub Releases, up to 2 GiB each):**
  * `pack_hd_textures.pck` — High-resolution CC0 PBR textures (concrete, rusted metal, foliage, asphalt, grime).
  * `pack_models_weapons.pck` — Detailed CC0 3D firearm & attachment meshes.
  * `pack_models_zombies.pck` — Detailed rigged CC0 zombie meshes & animations.
  * `pack_audio_hd.pck` — High-bitrate spatial gunshots, zombie vocals, weather, and dynamic combat music.
  * Future expansion packs (`pack_zone_dark_aether.pck`, etc.).
* **In-App Pack Manager:** Fetches `manifest.json` from the public GitHub Release URL, shows pack sizes & SHA-256 status, downloads with pause/resume to `user://packs/` (excluded from iCloud backup), verifies SHA-256, and mounts via `ProjectSettings.load_resource_pack()`. When offline, skips network checks and mounts all locally cached `.pck` packs automatically.

### GitHub Actions CI Workflow (`.github/workflows/build-ios.yml`)
1. Runs on standard free `macos-latest` runner on a **public** GitHub repository.
2. Downloads pinned **Godot 4.7.2-stable** (or **4.8-stable**) macOS binary + matching iOS export templates (cached in GitHub Actions' 10 GB cache so subsequent builds are fast).
3. Runs `godot --headless --import` followed by `godot --headless --export-release "iOS" build/ios/AshfallDeadzone.xcodeproj`.
4. Injects `UIFileSharingEnabled` / `CADisableMinimumFrameDurationOnPhone=true` (required on iOS to unlock **120fps ProMotion!**) and `GCSupportsControllerUserInteraction=true` into `Info.plist`.
5. Compiles with `xcodebuild -project ... -scheme ... -configuration Release -sdk iphoneos CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO CODE_SIGN_IDENTITY="" build`.
6. Packages `build/Release-iphoneos/*.app` into `Payload/` → zips as `AshfallDeadzone-unsigned.ipa`.
7. Publishes `AshfallDeadzone-unsigned.ipa` (and any built `.pck` packs + `manifest.json`) to a **GitHub Release** ready for direct download & sideloading.

---

## 7. Phased Update Roadmap

* **v0.1 (Initial Playable Release):** Complete 120fps iPhone 17 Pro open-world FPS with PlayStation controller + touch support, 3 concentric Threat Zones, 12 weapons + Pack-a-Punch I–III + 5 rarities + 4 ammo mods, 10 zombie variants + Zone III Boss, destructible props + 5 materials + 3-tier grid fortifications + 6 traps, 6 contract types, 6 perks, 4 field abilities, Exfil + Endless mode, persistent local Stash/Schematics, in-app `.pck` Pack Manager, and working GitHub Actions unsigned `.ipa` release pipeline.
* **v0.2 (Visual & Audio Upgrade Pack):** High-res CC0 PBR texture pack, upgraded 3D weapon & rigged zombie model `.pck` packs, richer spatial audio & dynamic combat music.
* **v0.3 (Endgame & Depth Expansion):** Weapon attachment workbench (optics/muzzles/mags), Dark Aether Rift endgame dungeon, 8+ additional weapons & Wonder Weapons, more contract types.
* **v0.4 (Vehicles & World Expansion):** Drivable/destructible vehicles, dynamic storms/weather events, new map biome pack.

---

## 8. Left to the Builder

* Exact GDScript folder structure, autoload singleton architecture, and signal bus design.
* Exact procedural PBR mesh/material construction for v0.1 modular buildings, terrain, weapons, and zombie silhouettes (so v0.1 looks gritty, readable, and atmospheric right away before v0.2 CC0 packs).
* Exact Godot 4 iOS `export_presets.cfg` settings, `Info.plist` patching script, and GitHub Actions YAML caching details.
* Automated headless GDScript unit/smoke tests (economy math, crafting recipes, save/load serialization, chunk streaming, contract state machine, Pack Manager manifest validation) that run in CI before every iOS build.
