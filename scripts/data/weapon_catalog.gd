class_name WeaponCatalog
extends RefCounted
## 12 realistic firearms + Arc-Rail Disruptor Wonder Prototype, 5 rarities, PaP I-III, 4 ammo mods.

const RARITY_NAMES: Array[String] = ["Common", "Uncommon", "Rare", "Epic", "Legendary"]
const RARITY_MULTIPLIERS: Array[float] = [1.0, 1.5, 2.0, 3.0, 4.0]
const RARITY_COLORS: Array[Color] = [
	Color(0.75, 0.78, 0.80),
	Color(0.24, 0.82, 0.36),
	Color(0.22, 0.56, 0.96),
	Color(0.68, 0.32, 0.95),
	Color(0.98, 0.68, 0.14),
]

const PAP_COSTS: Array[int] = [5000, 10000, 15000]
const PAP_DAMAGE_MULTIPLIERS: Array[float] = [1.0, 2.0, 4.0, 8.0]

const AMMO_MODS: Dictionary = {
	"napalm": {"name": "Napalm Burst", "cost": 2000, "color": Color(1.0, 0.42, 0.12), "dps": 18.0, "duration": 4.0},
	"cryo": {"name": "Cryo Freeze", "cost": 2000, "color": Color(0.32, 0.82, 1.0), "slow": 0.45, "duration": 3.5},
	"dead_wire": {"name": "Dead Wire", "cost": 2000, "color": Color(0.55, 0.72, 1.0), "stun": 2.0, "chain": 3},
	"shatter": {"name": "Shatter Blast", "cost": 2000, "color": Color(0.95, 0.85, 0.28), "armor_mult": 3.0, "radius": 3.5},
}

const WEAPONS: Dictionary = {
	"m4_carbine": {
		"name": "M4A1 Tactical", "class": "Assault Rifle", "damage": 32.0, "crit_mult": 2.0,
		"rpm": 780.0, "mag_size": 30, "reserve_max": 240, "reload_time": 1.85,
		"recoil_pitch": 0.018, "recoil_yaw": 0.008, "spread": 0.012, "ads_fov": 58.0,
		"range": 140.0, "pellets": 1, "auto": true, "cost": 1500, "color": Color(0.16, 0.17, 0.19),
	},
	"ak_heavy": {
		"name": "Kastov 762", "class": "Assault Rifle", "damage": 44.0, "crit_mult": 2.1,
		"rpm": 600.0, "mag_size": 30, "reserve_max": 210, "reload_time": 2.1,
		"recoil_pitch": 0.026, "recoil_yaw": 0.012, "spread": 0.016, "ads_fov": 56.0,
		"range": 150.0, "pellets": 1, "auto": true, "cost": 2000, "color": Color(0.32, 0.22, 0.14),
	},
	"bullpup_burst": {
		"name": "FAMAS-X Burst", "class": "Assault Rifle", "damage": 36.0, "crit_mult": 2.2,
		"rpm": 900.0, "mag_size": 36, "reserve_max": 252, "reload_time": 1.9,
		"recoil_pitch": 0.015, "recoil_yaw": 0.007, "spread": 0.010, "ads_fov": 55.0,
		"range": 145.0, "pellets": 1, "auto": true, "cost": 2250, "color": Color(0.20, 0.23, 0.21),
	},
	"pdw_9mm": {
		"name": "MP5-SD Recon", "class": "SMG", "damage": 25.0, "crit_mult": 1.8,
		"rpm": 840.0, "mag_size": 32, "reserve_max": 256, "reload_time": 1.55,
		"recoil_pitch": 0.014, "recoil_yaw": 0.009, "spread": 0.018, "ads_fov": 62.0,
		"range": 85.0, "pellets": 1, "auto": true, "cost": 1250, "color": Color(0.14, 0.15, 0.17),
	},
	"vector_smg": {
		"name": "Fennec 45", "class": "SMG", "damage": 23.0, "crit_mult": 1.8,
		"rpm": 1080.0, "mag_size": 40, "reserve_max": 320, "reload_time": 1.65,
		"recoil_pitch": 0.013, "recoil_yaw": 0.011, "spread": 0.022, "ads_fov": 64.0,
		"range": 75.0, "pellets": 1, "auto": true, "cost": 1750, "color": Color(0.24, 0.24, 0.22),
	},
	"pump_12ga": {
		"name": "Bryson 890 Pump", "class": "Shotgun", "damage": 24.0, "crit_mult": 1.5,
		"rpm": 85.0, "mag_size": 8, "reserve_max": 64, "reload_time": 2.4,
		"recoil_pitch": 0.055, "recoil_yaw": 0.018, "spread": 0.068, "ads_fov": 65.0,
		"range": 38.0, "pellets": 8, "auto": false, "cost": 1500, "color": Color(0.18, 0.16, 0.15),
	},
	"semi_breacher": {
		"name": "Haymaker Breacher", "class": "Shotgun", "damage": 18.0, "crit_mult": 1.4,
		"rpm": 260.0, "mag_size": 12, "reserve_max": 96, "reload_time": 2.25,
		"recoil_pitch": 0.038, "recoil_yaw": 0.016, "spread": 0.075, "ads_fov": 66.0,
		"range": 32.0, "pellets": 7, "auto": true, "cost": 2500, "color": Color(0.22, 0.22, 0.24),
	},
	"dmr_marksman": {
		"name": "EBR-14 Marksman", "class": "Marksman", "damage": 78.0, "crit_mult": 2.6,
		"rpm": 320.0, "mag_size": 20, "reserve_max": 140, "reload_time": 2.2,
		"recoil_pitch": 0.032, "recoil_yaw": 0.008, "spread": 0.005, "ads_fov": 42.0,
		"range": 240.0, "pellets": 1, "auto": false, "cost": 2500, "color": Color(0.24, 0.26, 0.22),
	},
	"amr_sniper": {
		"name": "Victus .50 AMR", "class": "Sniper", "damage": 240.0, "crit_mult": 3.2,
		"rpm": 48.0, "mag_size": 5, "reserve_max": 45, "reload_time": 2.9,
		"recoil_pitch": 0.075, "recoil_yaw": 0.015, "spread": 0.002, "ads_fov": 24.0,
		"range": 360.0, "pellets": 1, "auto": false, "cost": 3500, "color": Color(0.19, 0.21, 0.18),
	},
	"saw_lmg": {
		"name": "Bruen Mk9 SAW", "class": "LMG", "damage": 38.0, "crit_mult": 1.9,
		"rpm": 720.0, "mag_size": 100, "reserve_max": 400, "reload_time": 3.6,
		"recoil_pitch": 0.022, "recoil_yaw": 0.013, "spread": 0.020, "ads_fov": 56.0,
		"range": 160.0, "pellets": 1, "auto": true, "cost": 3000, "color": Color(0.21, 0.22, 0.19),
	},
	"pistol_9mm": {
		"name": "X12 Sidearm", "class": "Pistol", "damage": 28.0, "crit_mult": 2.0,
		"rpm": 450.0, "mag_size": 17, "reserve_max": 136, "reload_time": 1.3,
		"recoil_pitch": 0.016, "recoil_yaw": 0.006, "spread": 0.011, "ads_fov": 65.0,
		"range": 70.0, "pellets": 1, "auto": false, "cost": 500, "color": Color(0.15, 0.15, 0.17),
	},
	"revolver_44": {
		"name": "Basilisk .44", "class": "Pistol", "damage": 115.0, "crit_mult": 2.8,
		"rpm": 145.0, "mag_size": 6, "reserve_max": 60, "reload_time": 2.1,
		"recoil_pitch": 0.058, "recoil_yaw": 0.014, "spread": 0.007, "ads_fov": 58.0,
		"range": 95.0, "pellets": 1, "auto": false, "cost": 1500, "color": Color(0.45, 0.47, 0.50),
	},
	"arc_rail_disruptor": {
		"name": "Arc-Rail Disruptor", "class": "Wonder Prototype", "damage": 190.0, "crit_mult": 2.5,
		"rpm": 210.0, "mag_size": 24, "reserve_max": 168, "reload_time": 2.0,
		"recoil_pitch": 0.020, "recoil_yaw": 0.005, "spread": 0.003, "ads_fov": 52.0,
		"range": 220.0, "pellets": 1, "auto": true, "cost": 8000, "color": Color(0.12, 0.58, 0.92),
		"wonder": true, "chain_targets": 4,
	},
}


static func compute_damage(weapon_id: String, rarity_idx: int, pap_tier: int, is_crit: bool) -> float:
	if not WEAPONS.has(weapon_id):
		return 0.0
	var w: Dictionary = WEAPONS[weapon_id]
	var r_mult: float = RARITY_MULTIPLIERS[clampi(rarity_idx, 0, RARITY_MULTIPLIERS.size() - 1)]
	var p_mult: float = PAP_DAMAGE_MULTIPLIERS[clampi(pap_tier, 0, PAP_DAMAGE_MULTIPLIERS.size() - 1)]
	var dmg: float = float(w["damage"]) * r_mult * p_mult
	if is_crit:
		dmg *= float(w["crit_mult"])
	return dmg


static func get_pap_mag_size(weapon_id: String, pap_tier: int) -> int:
	if not WEAPONS.has(weapon_id):
		return 0
	var base_mag: int = int(WEAPONS[weapon_id]["mag_size"])
	return base_mag * (1 + clampi(pap_tier, 0, 3))
