class_name CraftCatalog
extends RefCounted
## Fortifications (4 pieces x 3 tiers), 6 tactical traps, field recipes, 6 perks, 4 field abilities, schematics.

const FORT_TIERS: Array[Dictionary] = [
	{"name": "Wood", "hp_mult": 1.0, "material": "timber", "cost": 15, "color": Color(0.55, 0.38, 0.22)},
	{"name": "Reinforced Stone", "hp_mult": 2.4, "material": "masonry", "cost": 20, "color": Color(0.52, 0.54, 0.56)},
	{"name": "Welded Steel", "hp_mult": 4.8, "material": "scrap", "cost": 25, "color": Color(0.28, 0.34, 0.40)},
]

const FORT_PIECES: Dictionary = {
	"full_wall": {"name": "Full Wall", "base_hp": 260.0, "size": Vector3(3.0, 3.0, 0.35), "blocks_path": true},
	"half_wall": {"name": "Half Wall (Cover)", "base_hp": 180.0, "size": Vector3(3.0, 1.35, 0.35), "blocks_path": true},
	"ramp": {"name": "Ramp / Stairs", "base_hp": 220.0, "size": Vector3(3.0, 3.0, 3.0), "blocks_path": false},
	"floor": {"name": "Floor / Ceiling", "base_hp": 220.0, "size": Vector3(3.0, 0.25, 3.0), "blocks_path": false},
}

const TRAPS: Dictionary = {
	"floor_spikes": {
		"name": "Floor Spikes", "mount": "floor", "damage": 28.0, "cooldown": 1.0, "charges": 40,
		"slow": 0.55, "cost": {"timber": 10, "scrap": 15}, "color": Color(0.55, 0.58, 0.62),
	},
	"electric_ceiling": {
		"name": "Ceiling Electric Field", "mount": "floor", "damage": 95.0, "cooldown": 2.5, "charges": 28,
		"radius": 4.5, "cost": {"scrap": 15, "electronics": 12}, "color": Color(0.22, 0.72, 1.0),
	},
	"wall_launcher": {
		"name": "Wall Launcher", "mount": "full_wall", "damage": 35.0, "cooldown": 3.0, "charges": 25,
		"knockback": 12.0, "cost": {"scrap": 20, "electronics": 8}, "color": Color(0.88, 0.62, 0.18),
	},
	"sentry_turret": {
		"name": "Auto-Sentry Turret", "mount": "floor", "damage": 42.0, "cooldown": 0.22, "charges": 120,
		"range": 22.0, "cost": {"scrap": 30, "electronics": 18}, "color": Color(0.24, 0.32, 0.26),
	},
	"cryo_pad": {
		"name": "Cryo Freeze Pad", "mount": "floor", "damage": 18.0, "cooldown": 4.0, "charges": 20,
		"freeze_time": 3.0, "cost": {"scrap": 12, "electronics": 10, "aether": 4}, "color": Color(0.45, 0.90, 1.0),
	},
	"barbed_c4": {
		"name": "Barbed Wire & C4 Mine", "mount": "floor", "damage": 260.0, "cooldown": 0.5, "charges": 3,
		"radius": 5.5, "cost": {"scrap": 18, "masonry": 10}, "color": Color(0.82, 0.22, 0.18),
	},
}

const FIELD_RECIPES: Dictionary = {
	"ammo_crate": {"name": "Craft Reserve Ammo", "cost": {"scrap": 15}, "grants": "ammo_refill"},
	"armor_plates": {"name": "Craft 3 Armor Plates", "cost": {"scrap": 12, "masonry": 8}, "grants": "armor_plates"},
	"frag_pack": {"name": "Craft 2 Frag Grenades", "cost": {"scrap": 10, "electronics": 4}, "grants": "lethals"},
	"decoy_pack": {"name": "Craft 2 Cryo Decoys", "cost": {"electronics": 8, "aether": 2}, "grants": "tacticals"},
}

const PERKS: Dictionary = {
	"juggernog": {"name": "Juggernog", "cost": 2000, "desc": "+100 Max Health", "color": Color(0.88, 0.16, 0.18)},
	"speed_cola": {"name": "Speed Cola", "cost": 2000, "desc": "45% Faster Reload & Plating", "color": Color(0.18, 0.78, 0.28)},
	"stamin_up": {"name": "Stamin-Up", "cost": 2000, "desc": "+22% Sprint & Slide Speed", "color": Color(0.95, 0.72, 0.14)},
	"quick_revive": {"name": "Quick Revive", "cost": 2000, "desc": "Faster Regen + 1 Solo Self-Revive", "color": Color(0.24, 0.68, 0.95)},
	"deadshot": {"name": "Deadshot Daiquiri", "cost": 2000, "desc": "+35% Crit Damage & Tighter Aim Assist", "color": Color(0.85, 0.42, 0.14)},
	"phd_flopper": {"name": "PhD Flopper", "cost": 2000, "desc": "Explosive Immunity + Slide Shockwave", "color": Color(0.68, 0.22, 0.88)},
}

const ABILITIES: Dictionary = {
	"energy_mine": {"name": "Energy Mine", "kills_to_charge": 15, "desc": "Detonates a 3-pulse Aether blast around you"},
	"frenzied_guard": {"name": "Frenzied Guard", "kills_to_charge": 18, "desc": "Refills Armor & restores armor on every kill for 10s"},
	"aether_shroud": {"name": "Aether Shroud", "kills_to_charge": 16, "desc": "Cloak invisible to zombies for 7s"},
	"healing_aura": {"name": "Healing Aura", "kills_to_charge": 14, "desc": "Instant full health restore + knockback wave"},
}

const SCHEMATICS: Dictionary = {
	"aether_tool_rare": {"name": "Rare Aether Tool", "cost": {"scrap": 40, "aether": 10}, "item_type": "aether_tool", "tier": 2},
	"aether_tool_epic": {"name": "Epic Aether Tool", "cost": {"scrap": 70, "electronics": 30, "aether": 25}, "item_type": "aether_tool", "tier": 3},
	"pap_crystal_1": {"name": "Raw Aetherium Crystal (PaP I)", "cost": {"scrap": 50, "aether": 20}, "item_type": "pap_crystal", "tier": 1},
	"pap_crystal_2": {"name": "Refined Aetherium Crystal (PaP II)", "cost": {"electronics": 40, "aether": 45}, "item_type": "pap_crystal", "tier": 2},
	"arc_rail_blueprint": {"name": "Arc-Rail Disruptor Blueprint", "cost": {"scrap": 90, "electronics": 60, "aether": 75}, "item_type": "weapon", "weapon_id": "arc_rail_disruptor"},
}
